#include <sophia/main_view_model.hpp>

#include <titania/settings.hpp>

#include <QBuffer>
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QFutureWatcher>
#include <QImageReader>
#include <QSettings>
#include <QPromise>
#include <QThreadPool>

#include <algorithm>
#include <cmath>
#include <limits>
#include <type_traits>
#include <utility>

namespace sophia {
namespace {

// A song still counts as playing this long after its end.
constexpr double songTail = 3;
// The canvas counts on by itself. It is told the time this often, and when it is further off than this.
constexpr double tellEvery = 0.25;
constexpr double tellWhenOff = 0.05;

template<class Task>
auto runInPool(Task task)
{
    using Result = std::invoke_result_t<Task>;
    QPromise<Result> promise;
    auto future = promise.future();
    QThreadPool::globalInstance()->start([promise = std::move(promise), task = std::move(task)]() mutable {
        promise.start();
        if constexpr (std::is_void_v<Result>) {
            task();
        } else {
            promise.addResult(task());
        }
        promise.finish();
    });
    return future;
}

MkaBytes bytes(const QByteArray& value)
{
    return {reinterpret_cast<const uint8_t*>(value.constData()), size_t(value.size())};
}

QString text(MkaBytes value)
{
    return value.size ? QString::fromUtf8(reinterpret_cast<const char*>(value.data), qsizetype(value.size)) : QString();
}

QString lastError()
{
    MkaBytes error{};
    mka_last_error(&error);
    return text(error);
}

struct StartResult {
    native::Player player;
    Preferences preferences;
    QString notice;
    QString error;
};

StartResult initialize(const LaunchOptions& options)
{
    StartResult result;
    const QSettings settings;
    auto& prefs = result.preferences;
    if (options.persistent) {
        prefs.lastFolder = settings.value(QStringLiteral("files/lastFolder")).toString();
        prefs.skipSeconds = settings.value(QStringLiteral("playback/skip"), 10).toInt();
        prefs.exclusive = settings.value(QStringLiteral("playback/exclusive"), false).toBool();
        prefs.lyricsVisible = settings.value(QStringLiteral("view/lyrics"), true).toBool();
    }
    if (std::ranges::find(MainViewModel::skipChoices, prefs.skipSeconds) == std::end(MainViewModel::skipChoices)) {
        prefs.skipSeconds = 10;
    }
    const auto data = options.data.toUtf8();
    const auto audio = options.audioOutput.toUtf8();
    MkaPlayer* player = nullptr;
    if (mka_create(bytes(data), bytes(audio), prefs.exclusive, &player) != 0) {
        result.error = lastError();
        return result;
    }
    result.player = native::Player(player, mka_destroy);
    size_t size = 0;
    if (mka_notice(player, nullptr, 0, &size) == 0 && size > 0) {
        QByteArray notice(qsizetype(size), Qt::Uninitialized);
        if (mka_notice(player, reinterpret_cast<uint8_t*>(notice.data()), size, &size) == 0
            && size <= size_t(notice.size())) {
            result.notice = QString::fromUtf8(notice.constData(), qsizetype(size));
        }
    }
    return result;
}

QString formatAudio(int rate, const QString& format)
{
    QStringList fields;
    if (rate > 0) {
        fields << MainViewModel::tr("%1 kHz").arg(double(rate) / 1000, 0, 'g', 6);
    }
    if (!format.isEmpty()) {
        if (format.compare(QStringLiteral("float"), Qt::CaseInsensitive) == 0) {
            fields << MainViewModel::tr("32-bit float");
        } else if (format.compare(QStringLiteral("double"), Qt::CaseInsensitive) == 0) {
            fields << MainViewModel::tr("64-bit float");
        } else {
            fields << format.toUpper();
        }
    }
    return fields.join(QStringLiteral(" · "));
}

QImage coverImage(MkaBytes bytes)
{
    if (!bytes.size) {
        return {};
    }
    QBuffer buffer;
    buffer.setData(QByteArray::fromRawData(reinterpret_cast<const char*>(bytes.data), qsizetype(bytes.size)));
    buffer.open(QIODevice::ReadOnly);
    QImageReader reader(&buffer);
    reader.setAutoTransform(true);
    const QSize dimensions = reader.size();
    if (dimensions.isValid() && (dimensions.width() > 640 || dimensions.height() > 640)) {
        reader.setScaledSize(dimensions.scaled(640, 640, Qt::KeepAspectRatio));
    }
    return reader.read();
}

}

QString clockText(double seconds)
{
    const auto whole = qint64(std::floor(std::clamp(seconds, 0.0, double(std::numeric_limits<int>::max()))));
    const auto minutes = whole / 60;
    const QString rest = QStringLiteral("%1:%2").arg(minutes % 60, whole >= 3600 ? 2 : 1, 10, QLatin1Char('0'))
        .arg(whole % 60, 2, 10, QLatin1Char('0'));
    return whole >= 3600 ? QStringLiteral("%1:%2").arg(whole / 3600).arg(rest) : rest;
}

TrackModel::TrackModel(QObject* parent) : QAbstractTableModel(parent)
{
}

int TrackModel::rowCount(const QModelIndex& parent) const
{
    return parent.isValid() ? 0 : count_;
}

int TrackModel::columnCount(const QModelIndex& parent) const
{
    return parent.isValid() ? 0 : 3;
}

QVariant TrackModel::data(const QModelIndex& index, int role) const
{
    if (!index.isValid()) {
        return {};
    }
    if (role == Qt::TextAlignmentRole && index.column() != 1) {
        return int(Qt::AlignRight | Qt::AlignVCenter);
    }
    if (role != Qt::DisplayRole && role != Qt::ToolTipRole) {
        return {};
    }
    const auto chapter = track(index.row());
    switch (index.column()) {
    case 0: return index.row() + 1;
    case 1: return chapter.title.size ? text(chapter.title) : tr("Track %1").arg(index.row() + 1);
    case 2: return clockText(chapter.end - chapter.start);
    default: return {};
    }
}

QVariant TrackModel::headerData(int section, Qt::Orientation orientation, int role) const
{
    if (orientation != Qt::Horizontal || role != Qt::DisplayRole) {
        return {};
    }
    switch (section) {
    case 0: return tr("#");
    case 1: return tr("Track");
    case 2: return tr("Length");
    default: return {};
    }
}

void TrackModel::replace(native::Snapshot snapshot, int count)
{
    beginResetModel();
    snapshot_ = std::move(snapshot);
    count_ = count;
    endResetModel();
}

MkaChapter TrackModel::track(int row) const
{
    MkaChapter chapter{};
    if (row >= 0 && row < count_) {
        mka_chapter(snapshot_.get(), size_t(row), &chapter);
    }
    return chapter;
}

MainViewModel::MainViewModel(QObject* parent)
    : QObject(parent)
    , status_(tr("Ready"))
    , canvas_(QCoreApplication::applicationDirPath() + QStringLiteral("/canvas/SophiaCanvas.exe"))
{
    poll_.setInterval(40);
    connect(&poll_, &QTimer::timeout, this, [this] {
        refresh();
        followSong();
    });
    connect(&canvas_, &services::Canvas::stateChanged, this, &MainViewModel::updatePicture);
    connect(&canvas_, &services::Canvas::stopped, this, &MainViewModel::finishStopping);
}

QString MainViewModel::applicationVersion()
{
    return QStringLiteral(MKA_PROJECT_VERSION);
}

void MainViewModel::start(LaunchOptions options)
{
    if (!options_.path.isEmpty()) options.path = std::move(options_.path);
    options_ = std::move(options);
    canvas_.setData(options_.data + QStringLiteral("/canvas"));
    canvas_.setArguments(options_.canvasArguments);
    starting_ = true;
    status_ = tr("Starting playback engine…");
    emit feedbackChanged();
    auto* job = new QFutureWatcher<StartResult>(this);
    connect(job, &QFutureWatcher<StartResult>::finished, this, [this, job] {
        auto result = job->future().takeResult();
        job->deleteLater();
        starting_ = false;
        player_ = std::move(result.player);
        if (stopping_) {
            stop();
            return;
        }
        preferences_ = std::move(result.preferences);
        storeNotice_ = std::move(result.notice);
        if (!player_) {
            status_ = tr("Playback unavailable");
            setFailure(result.error);
            return;
        }
        emit preferencesChanged();

        MkaPlayback state{};
        const MkaSnapshot* handle = nullptr;
        if (mka_snapshot(player_.get(), &handle, &state) == 0) {
            const native::Snapshot snapshot(handle, mka_snapshot_free);
            if (options_.path.isEmpty()) {
                options_.path = text(state.last_album);
            }
        }
        if (!options_.path.isEmpty()) {
            open(std::exchange(options_.path, {}));
        }
        refresh(true);
        poll_.start();
    });
    job->setFuture(runInPool([options = options_] { return initialize(options); }));
}

void MainViewModel::stop()
{
    stopping_ = true;
    poll_.stop();
    pendingExtras_.reset();
    pendingComment_.clear();
    ++extrasVersion_;
    if (starting_) {
        return;
    }
    stopsLeft_ = player_ ? 2 : 1;
    canvas_.stop();
    if (!player_) {
        return;
    }
    auto* job = new QFutureWatcher<void>(this);
    connect(job, &QFutureWatcher<void>::finished, this, [this, job] {
        job->deleteLater();
        finishStopping();
    });
    job->setFuture(runInPool([player = std::exchange(player_, {})]() mutable { player.reset(); }));
}

void MainViewModel::finishStopping()
{
    if (--stopsLeft_ == 0) {
        emit stopped();
    }
}

// Tells the canvas which song is playing and where it is.
void MainViewModel::followSong()
{
    MkaClock clock{};
    if (!player_ || mka_clock(player_.get(), &clock) != 0) {
        return;
    }
    const auto& songs = extras_.songs;
    int song = -1;
    int next = 0;
    for (int i = 0; playable() && i < songs.size() && songs[i].start <= clock.position + 0.001; ++i) {
        song = clock.position < songs[i].start + songs[i].length + songTail ? i : -1;
        next = i + 1;
    }
    const bool newSong = song != song_;
    if (newSong) {
        song_ = song;
        canvas_.setSong(song < 0 ? QString() : songs[song].folder);
        updatePicture();
    }
    canvas_.setNext(playable() && next < songs.size() ? songs[next].folder : QString());
    if (song < 0) {
        return;
    }
    const bool running = clock.running != 0;
    const double since = told_.isValid() ? double(told_.nsecsElapsed()) / 1e9 : 0;
    const double off = std::abs(clock.position - toldPosition_ - (toldRunning_ ? since : 0));
    if (newSong || running != toldRunning_ || off > (running ? tellWhenOff : 0) || (running && since >= tellEvery)) {
        toldPosition_ = clock.position;
        toldRunning_ = running;
        told_.start();
        canvas_.setTime(clock.position - songs[song].start, running);
    }
}

void MainViewModel::updatePicture()
{
    auto next = Picture::NoAlbum;
    if (playable()) {
        if (!extras_.read) {
            next = Picture::Preparing;
        } else if (song_ < 0) {
            next = Picture::NoCues;
        } else {
            switch (canvas_.state()) {
            case services::Canvas::State::Off:
            case services::Canvas::State::Starting: next = Picture::Preparing; break;
            case services::Canvas::State::Drawing: next = Picture::Shown; break;
            case services::Canvas::State::Failed: next = Picture::Failed; break;
            }
        }
    }
    if (picture_ != next) {
        picture_ = next;
        emit pictureChanged();
    }
}

bool MainViewModel::acceptsAlbum(const QString& path)
{
    const auto name = QFileInfo(path).fileName();
    return name.size() > 5 && name.endsWith(QStringLiteral(".sofi"), Qt::CaseInsensitive);
}

void MainViewModel::open(const QString& path)
{
    if (path.isEmpty() || stopping_) {
        return;
    }
    if (!player_) {
        options_.path = path;
        return;
    }
    if (!acceptsAlbum(path)) {
        setFailure(tr("Choose a Sophia album (.sofi)."));
        return;
    }
    const auto absolutePath = QDir::toNativeSeparators(QFileInfo(path).absoluteFilePath());
    const auto encoded = absolutePath.toUtf8();
    if (mka_open(player_.get(), bytes(encoded)) != 0) {
        setFailure(lastError());
        return;
    }
    failure_.clear();
    const auto folder = QFileInfo(absolutePath).absolutePath();
    if (preferences_.lastFolder != folder) {
        preferences_.lastFolder = folder;
        savePreference(QStringLiteral("files/lastFolder"), folder);
    }
}

bool MainViewModel::playable() const
{
    return playback_.state == MKA_PAUSED || playback_.state == MKA_PLAYING || playback_.state == MKA_FINISHED;
}

double MainViewModel::trackPosition() const
{
    return std::clamp(playback_.position - tracks_.track(playback_.chapter).start, 0.0, trackDuration());
}

double MainViewModel::trackDuration() const
{
    const auto track = tracks_.track(playback_.chapter);
    return track.end > track.start ? track.end - track.start : std::max(0.0, playback_.duration);
}

void MainViewModel::action(MkaAction command, double value)
{
    if (player_ && mka_action(player_.get(), command, value) != 0) {
        setFailure(lastError());
    }
}

void MainViewModel::closeAlbum() { action(MKA_CLOSE); }
void MainViewModel::togglePlay()
{
    if (playback_.state == MKA_FINISHED) action(MKA_SEEK, 0);
    if (playable()) action(playback_.state == MKA_PLAYING ? MKA_PAUSE : MKA_PLAY);
}
void MainViewModel::selectTrack(int row) { if (playable() && row >= 0 && row < tracks_.rowCount()) action(MKA_TRACK, row); }
void MainViewModel::previous() { action(MKA_PREVIOUS); }
void MainViewModel::next() { action(MKA_NEXT); }
void MainViewModel::skip(int direction) { action(MKA_SKIP, direction * preferences_.skipSeconds); }

void MainViewModel::seekWithinTrack(double fraction)
{
    if (!playable() || !std::isfinite(fraction)) {
        return;
    }
    const auto track = tracks_.track(playback_.chapter);
    const auto duration = trackDuration();
    // Keep the right edge on this track when another one follows it.
    const auto end = playback_.chapter + 1 < tracks_.rowCount() ? std::max(0.0, duration - 0.001) : duration;
    action(MKA_SEEK, track.start + std::min(std::clamp(fraction, 0.0, 1.0) * duration, end));
}

void MainViewModel::setVolume(double value) { action(MKA_VOLUME, std::clamp(value, 0.0, 100.0)); }
void MainViewModel::adjustVolume(int delta) { setVolume(playback_.volume + delta); }
void MainViewModel::toggleMute() { action(MKA_MUTE, !playback_.muted); }

QVariantMap MainViewModel::settingsValues() const
{
    if (!options_.persistent || !ready()) return {};
    return {
        {QStringLiteral("files/lastFolder"), preferences_.lastFolder},
        {QStringLiteral("playback/skip"), preferences_.skipSeconds},
        {QStringLiteral("playback/exclusive"), preferences_.exclusive},
        {QStringLiteral("view/lyrics"), preferences_.lyricsVisible},
    };
}

void MainViewModel::savePreference(const QString& key, const QVariant& value)
{
    if (options_.persistent) {
        titania::writeSettings({{key, value}});
    }
}

void MainViewModel::setSkipSeconds(int value)
{
    if (std::ranges::find(skipChoices, value) == std::end(skipChoices) || preferences_.skipSeconds == value) {
        return;
    }
    preferences_.skipSeconds = value;
    savePreference(QStringLiteral("playback/skip"), value);
    emit preferencesChanged();
}

void MainViewModel::setExclusive(bool enabled)
{
    if (preferences_.exclusive != enabled) {
        preferences_.exclusive = enabled;
        savePreference(QStringLiteral("playback/exclusive"), enabled);
        action(MKA_EXCLUSIVE, enabled);
        emit preferencesChanged();
    }
}

void MainViewModel::setLyricsVisible(bool visible)
{
    if (preferences_.lyricsVisible != visible) {
        preferences_.lyricsVisible = visible;
        savePreference(QStringLiteral("view/lyrics"), visible);
        emit preferencesChanged();
    }
}

void MainViewModel::setFailure(const QString& message)
{
    failure_ = message;
    notice_ = message;
    emit feedbackChanged();
}

void MainViewModel::refresh(bool force)
{
    uint64_t revision = 0;
    if (mka_revision(player_.get(), &revision) != 0 || (!force && revision == revision_)) {
        return;
    }
    revision_ = revision;
    MkaPlayback state{};
    const MkaSnapshot* handle = nullptr;
    if (mka_snapshot(player_.get(), &handle, &state) != 0) {
        setFailure(lastError());
        return;
    }
    native::Snapshot snapshot(handle, mka_snapshot_free);
    playback_ = {MkaState(state.state), state.chapter, state.position, state.duration, state.volume, state.mute != 0};
    const bool cycleChanged = generation_ != state.generation;
    const bool newAlbum = cycleChanged || wasPlayable_ != playable();
    if (newAlbum) {
        generation_ = state.generation;
        wasPlayable_ = playable();
        ++extrasVersion_;
        pendingExtras_.reset();
        pendingComment_.clear();
        extras_ = {};
        album_ = {text(state.path), text(state.title), text(state.artist), text(state.date),
            text(state.genre), state.embedded_lyrics != 0};
        tracks_.replace(snapshot, int(std::min(state.chapter_count, size_t(std::numeric_limits<int>::max()))));
        if (playable()) {
            loadExtras(snapshot, text(state.comment));
            if (options_.seek) {
                action(MKA_SEEK, *std::exchange(options_.seek, {}));
            }
            if (std::exchange(options_.play, false)) {
                action(MKA_PLAY);
            }
        }
        emit albumChanged();
        emit extrasChanged();
    }
    if (newAlbum) {
        followSong();
        updatePicture();
    }
    const bool changedFeedback = updateFeedback(state, newAlbum || force);
    updateLyric(state.position, text(state.lyric).trimmed());
    emit playbackChanged();
    if (changedFeedback) emit feedbackChanged();
}

bool MainViewModel::updateFeedback(const MkaPlayback& state, bool contextChanged)
{
    bool changed = false;
    const bool saveFailed = state.save_failed != 0;
    if (contextChanged || feedbackState_ != playback_.state || feedbackEngineError_ != state.engine_error
        || feedbackSaveFailed_ != saveFailed) {
        feedbackState_ = playback_.state;
        feedbackEngineError_ = state.engine_error;
        feedbackSaveFailed_ = saveFailed;

        QString status;
        switch (playback_.state) {
        case MKA_IDLE: status = tr("Ready"); break;
        case MKA_LOADING: status = tr("Opening album…"); break;
        case MKA_PAUSED: status = tr("Paused"); break;
        case MKA_PLAYING: status = tr("Playing"); break;
        case MKA_FINISHED: status = tr("Finished"); break;
        case MKA_MISSING: status = tr("File unavailable"); break;
        case MKA_FAILED: status = tr("Playback failed"); break;
        }
        QString notice = playbackNotice(state);
        changed = status != status_ || notice != notice_;
        status_ = std::move(status);
        notice_ = std::move(notice);
    }

    AudioDetails audio;
    if (playable()) {
        audio = {text(state.driver), text(state.codec), text(state.input_format), text(state.output_format),
            state.sample_rate, state.output_rate, state.channels, state.exclusive != 0};
    }
    if (audio != audioDetails_) {
        audioDetails_ = std::move(audio);
        auto format = describeAudio(audioDetails_);
        changed = changed || format != format_;
        format_ = std::move(format);
    }
    return changed;
}

QString MainViewModel::playbackNotice(const MkaPlayback& state) const
{
    if (state.rejection.size) return text(state.rejection);
    if (playback_.state == MKA_MISSING) {
        return tr("The file could not be found. Reconnect its drive or open it from its current location.\n%1").arg(album_.path);
    }
    if (playback_.state == MKA_FAILED) {
        return tr("The album could not be played. Open another file or check the media and audio device.\n%1 (libmpv %2)")
            .arg(album_.path).arg(state.engine_error);
    }
    if (state.save_failed) {
        return tr("Playback positions could not be saved. Check available space and access to the data folder.");
    }
    if (!failure_.isEmpty()) {
        return failure_;
    }
    if (!extras_.error.isEmpty()) {
        return tr("Album artwork, notes or lyrics could not be read. %1").arg(extras_.error);
    }
    if (!extras_.cueError.isEmpty()) {
        return tr("There is no picture because the cue data could not be used: %1.").arg(extras_.cueError);
    }
    return storeNotice_;
}

QString MainViewModel::describeAudio(const AudioDetails& audio) const
{
    QStringList formats;
    const auto decoded = formatAudio(audio.sampleRate, audio.input);
    if (!audio.codec.isEmpty()) formats << audio.codec.toUpper();
    if (!decoded.isEmpty()) formats << decoded;
    if (audio.channels == 1) formats << tr("Mono");
    else if (audio.channels == 2) formats << tr("Stereo");
    else if (audio.channels > 2) formats << tr("%1 channels").arg(audio.channels);
    auto description = formats.join(QStringLiteral(" · "));
    if (audio.driver.isEmpty() || audio.driver == QStringLiteral("null") || audio.outputRate <= 0) {
        return description;
    }
    auto output = formatAudio(audio.outputRate, audio.output);
    if (audio.driver == QStringLiteral("wasapi")) {
        output += audio.exclusive ? tr(" (WASAPI exclusive)") : tr(" (WASAPI shared)");
    } else {
        output += tr(" (%1)").arg(audio.driver.toUpper());
    }
    return description + tr(" → %1").arg(output);
}


void MainViewModel::updateLyric(double position, const QString& live)
{
    Lyric next;
    next.timed = !extras_.cues.isEmpty() || album_.embeddedLyrics;
    next.available = playable() && (next.timed || !extras_.plain.isEmpty());
    if (!next.timed) {
        next.plain = extras_.plain;
    } else if (extras_.cues.isEmpty()) {
        if (!live.isEmpty()) next.runs.append({live, false});
    } else if (playback_.state != MKA_FINISHED) {
        const auto& cues = extras_.cues;
        const auto after = std::upper_bound(cues.cbegin(), cues.cend(), position,
            [](double time, const Cue& cue) { return time < cue.start; });
        if (after != cues.cbegin()) {
            const auto& cue = *std::prev(after);
            const bool active = position < cue.end || (after != cues.cend() && after->start - cue.end <= 0.5);
            if (active && cue.spans.isEmpty()) {
                next.runs.append({cue.text.trimmed(), false});
            } else if (active) {
                const auto elapsed = std::min(cue.end, position) - cue.start;
                for (const auto& span : cue.spans) {
                    next.runs.append({span.text, span.start && *span.start <= elapsed});
                }
            }
        }
    }
    if (lyric_ != next) {
        lyric_ = std::move(next);
        emit lyricChanged();
    }
}

void MainViewModel::loadExtras(native::Snapshot snapshot, QString comment)
{
    if (extrasLoading_) {
        pendingExtras_ = std::move(snapshot);
        pendingComment_ = std::move(comment);
        pendingExtrasVersion_ = extrasVersion_;
        return;
    }
    extrasLoading_ = true;
    const auto version = extrasVersion_;
    auto* job = new QFutureWatcher<Extras>(this);
    connect(job, &QFutureWatcher<Extras>::finished, this, [this, job, version] {
        auto result = job->future().takeResult();
        job->deleteLater();
        extrasLoading_ = false;
        if (!stopping_ && version == extrasVersion_) {
            extras_ = std::move(result);
            emit extrasChanged();
            followSong();
            updatePicture();
            refresh(true);
        }
        if (!stopping_ && pendingExtras_ && pendingExtrasVersion_ == extrasVersion_) {
            loadExtras(std::exchange(pendingExtras_, {}), std::exchange(pendingComment_, {}));
        }
    });
    job->setFuture(runInPool([snapshot = std::move(snapshot), comment = std::move(comment),
                              folder = maps_.filePath(QString::number(version)).toUtf8()] {
        Extras result;
        result.read = true;
        MkaMaps* songs = nullptr;
        size_t songCount = 0;
        if (mka_read_maps(snapshot.get(), bytes(folder), &songs, &songCount) == 0) {
            const native::Maps owner(songs, mka_maps_free);
            for (size_t i = 0; i < songCount; ++i) {
                MkaMap map{};
                if (mka_map(songs, i, &map) == 0) {
                    result.songs.append({text(map.folder), map.start, map.length});
                }
            }
        } else {
            result.cueError = lastError();
        }
        const auto normalizedComment = comment.simplified();
        bool addComment = !normalizedComment.isEmpty();
        MkaExtraInfo view{};
        MkaExtras* handle = nullptr;
        if (mka_read_extras(snapshot.get(), &handle, &view) != 0) {
            result.error = lastError();
            if (addComment) result.notes.append({tr("Comment"), comment});
            return result;
        }
        const native::Extras extras(handle, mka_extras_free);
        result.cover = coverImage(view.cover);
        result.plain = text(view.plain);
        for (size_t i = 0; i < view.notes; ++i) {
            MkaNote note{};
            if (mka_note(handle, i, &note) == 0) {
                auto body = text(note.text);
                if (addComment && body.simplified() == normalizedComment) addComment = false;
                result.notes.append({text(note.name), std::move(body)});
            }
        }
        if (addComment) result.notes.prepend({tr("Comment"), comment});
        result.cues.reserve(qsizetype(view.cues));
        for (size_t i = 0; i < view.cues; ++i) {
            MkaCue cue{};
            if (mka_cue(handle, i, &cue) != 0) continue;
            Cue item{text(cue.text), cue.start, cue.end, {}};
            item.spans.reserve(qsizetype(cue.spans));
            for (size_t j = 0; j < cue.spans; ++j) {
                MkaSpan span{};
                if (mka_span(handle, i, j, &span) == 0) {
                    item.spans.append({text(span.text), span.timed ? std::optional(span.start) : std::nullopt});
                }
            }
            result.cues.append(std::move(item));
        }
        return result;
    }));
}

void MainViewModel::refreshRecent()
{
    if (recentLoading_ || !player_) {
        return;
    }
    recentLoading_ = true;
    emit recentChanged();
    auto* job = new QFutureWatcher<QList<RecentAlbum>>(this);
    connect(job, &QFutureWatcher<QList<RecentAlbum>>::finished, this, [this, job] {
        recent_ = job->future().takeResult();
        recentLoading_ = false;
        job->deleteLater();
        emit recentChanged();
    });
    job->setFuture(runInPool([path = options_.data.toUtf8()] {
        QList<RecentAlbum> result;
        MkaRecent* handle = nullptr;
        size_t count = 0;
        if (mka_read_recent(bytes(path), &handle, &count) == 0) {
            const native::Recent recent(handle, mka_recent_free);
            for (size_t i = 0; i < count; ++i) {
                MkaRecentAlbum album{};
                if (mka_recent_album(handle, i, &album) == 0) {
                    result.append({text(album.path), text(album.title), album.exists != 0});
                }
            }
        }
        return result;
    }));
}

}

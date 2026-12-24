#include <mkaplayer/main_view_model.hpp>

#include <titania/settings.hpp>

#include <QBuffer>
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

namespace mkaplayer {
namespace {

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
        prefs.musicCamera = settings.value(QStringLiteral("city/musicCamera"),true).toBool();
        prefs.musicLights = settings.value(QStringLiteral("city/musicLights"),true).toBool();
        prefs.transitionLights = settings.value(QStringLiteral("city/transitionLights"),true).toBool();
        prefs.panelOpacity = std::clamp(settings.value(QStringLiteral("city/panelOpacity"), prefs.panelOpacity).toInt(), 45, 100);
        prefs.speed = std::clamp(settings.value(QStringLiteral("city/speed"), 1).toInt(), 0, 2);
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
    if (role==Qt::ToolTipRole && chapter.bpm>0)
        return tr("%1\n%2 BPM").arg(text(chapter.title)).arg(chapter.bpm,0,'f',1);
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
{
    poll_.setInterval(40);
    connect(&poll_, &QTimer::timeout, this, [this] { refresh(); });
}

QString MainViewModel::applicationVersion()
{
    return QStringLiteral(MKA_PROJECT_VERSION);
}

void MainViewModel::start(LaunchOptions options)
{
    if (!options_.path.isEmpty()) options.path = std::move(options_.path);
    options_ = std::move(options);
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
    if (!player_) {
        emit stopped();
        return;
    }
    auto* job = new QFutureWatcher<void>(this);
    connect(job, &QFutureWatcher<void>::finished, this, [this, job] {
        job->deleteLater();
        emit stopped();
    });
    job->setFuture(runInPool([player = std::exchange(player_, {})]() mutable { player.reset(); }));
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
        {QStringLiteral("city/speed"), preferences_.speed},
        {QStringLiteral("city/panelOpacity"), preferences_.panelOpacity},
        {QStringLiteral("city/transitionLights"), preferences_.transitionLights},
        {QStringLiteral("city/musicLights"), preferences_.musicLights},
        {QStringLiteral("city/musicCamera"), preferences_.musicCamera},
    };
}

void MainViewModel::savePreference(const QString& key, const QVariant& value)
{
    if (options_.persistent) {
        titania::writeSettings({{key, value}});
    }
}

void MainViewModel::setMusicCamera(bool enabled)
{
    if (preferences_.musicCamera==enabled) return;
    preferences_.musicCamera=enabled;
    savePreference(QStringLiteral("city/musicCamera"),enabled);
    emit preferencesChanged();
}

void MainViewModel::setMusicLights(bool enabled)
{
    if (preferences_.musicLights==enabled) return;
    preferences_.musicLights=enabled;
    savePreference(QStringLiteral("city/musicLights"),enabled);
    emit preferencesChanged();
}

void MainViewModel::setTransitionLights(bool enabled)
{
    if (preferences_.transitionLights==enabled) return;
    preferences_.transitionLights=enabled;
    savePreference(QStringLiteral("city/transitionLights"),enabled);
    emit preferencesChanged();
}

void MainViewModel::setPanelOpacity(int percent)
{
    percent = std::clamp(percent, 45, 100);
    if (percent == preferences_.panelOpacity) return;
    preferences_.panelOpacity = percent;
    savePreference(QStringLiteral("city/panelOpacity"), percent);
    emit preferencesChanged();
}

void MainViewModel::setSpeed(int index)
{
    if (index < 0 || index > 2 || index == preferences_.speed) return;
    preferences_.speed = index;
    savePreference(QStringLiteral("city/speed"), index);
    emit preferencesChanged();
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

MkaTempo MainViewModel::tempoAt(double seconds) const
{
    if (seconds<0 || seconds>=trackDuration()) return {};
    const int slot = int(seconds/2.);
    const auto& block = tempoBlocks_[(slot/8)%2];
    auto grid = block.index==slot/8 ? block.analysis.grids[slot%8] : MkaTempo{};
    // Seed empty slots immediately. Real phase and tempo estimates take
    // precedence as soon as look-ahead has identified the local beat.
    if (!grid.period && chapterBpm_>0) grid.period=60./chapterBpm_;
    return grid;
}

std::array<MainViewModel::Pulse,5> MainViewModel::musicAt(double seconds) const
{
    std::array<Pulse,5> result{};
    if (!preferences_.musicLights || !(seconds>=0 && seconds<trackDuration())) return result;
    const int index = int(seconds/16.);
    const auto& block = tempoBlocks_[index%2];
    if (block.index!=index) return result;

    // Sample by playback time so a seek never replays the skipped attacks.
    constexpr double decay[] = {.16,.18,.29,.42,.22};
    const auto& data = block.analysis;
    auto end = data.accents + data.count;
    auto it = std::lower_bound(data.accents,end,seconds-1.5,
        [](const MkaAccent& a,double t) { return a.time<t; });
    for (; it!=end && it->time<seconds+.05; ++it) {
        const double age = seconds-it->time;
        const double rise = std::clamp(1.+age/.05,0.,1.);
        for (size_t j=0; j<result.size(); ++j) {
            if (!it->strength[j]) continue;
            const float level = float(it->strength[j]*rise*rise*(3.-2.*rise)*
                                      std::exp(-std::max(age,0.)/decay[j]));
            if (level>result[j].strength) result[j]={age,level,it->plate};
        }
    }
    return result;
}

MainViewModel::Movement MainViewModel::movementAt(double seconds) const
{
    if (!preferences_.musicCamera || !(seconds>=0 && seconds<trackDuration())) return {};
    // A triangular window puts the build-up just ahead of a dense passage.
    // The current block includes 1.5 s of trailing hits. Only take future
    // hits from the next block beyond the seam so none count twice.
    const int index = int(seconds/16.);
    double bass=0, percussion=0, melody=0;
    for (int i=index; i<=index+1; ++i) {
        const auto& block=tempoBlocks_[i%2];
        if (block.index!=i) continue;
        const auto& data=block.analysis;
        const auto end=data.accents+data.count;
        const double from=i==index ? seconds-1.2 : i*16.;
        const double to=std::min(seconds+1.8,(i+1)*16.);
        auto it=std::lower_bound(data.accents,end,from,
            [](const MkaAccent& a,double t) { return a.time<t; });
        for (; it!=end && it->time<to; ++it) {
            const double w=(1.-std::abs(it->time-seconds-.3)/1.5)/1.5;
            const auto& s=it->strength;
            bass+=w*s[0];
            percussion+=w*(s[1]+s[2]+s[3]);
            melody+=w*s[4];
        }
    }
    const auto ease=[](double v) {
        v=std::clamp(v,0.,1.);
        return v*v*(3.-2.*v);
    };
    const double drive=ease((bass+percussion+melody)/6.5);
    const double rotation=ease((percussion+.65*melody+.35*bass)/4.2);
    const double lift=ease((percussion+1.5*melody)/3.4)*(1.-.65*ease(bass/3.));
    return {drive,rotation,lift};
}

void MainViewModel::detectTempo()
{
    if (probing_ || stopping_ || !playable() || trackDuration()<=0.) return;
    const double position = trackPosition();
    int index = int(position/16.);
    if (tempoBlocks_[index%2].index==index) {
        // Keep the next block ready beyond the most distant visible line.
        if ((index+1)*16.>position+8. || (index+1)*16.>=trackDuration()) return;
        ++index;
        if (tempoBlocks_[index%2].index==index) return;
    }
    probing_ = true;
    auto* job = new QFutureWatcher<TempoBlock>(this);
    connect(job, &QFutureWatcherBase::finished, this,
            [this, job, chapter=playback_.chapter, generation=generation_] {
        probing_ = false;
        job->deleteLater();
        if (stopping_ || !playable()) return;
        const auto result = job->result();
        const int current = int(trackPosition()/16.);
        if (generation==generation_ && chapter==playback_.chapter &&
            (result.index==current || result.index==current+1)) {
            tempoBlocks_[result.index%2] = result;
            emit playbackChanged();
        }
        detectTempo();
    });
    job->setFuture(runInPool([path=album_.path.toUtf8(), start=tracks_.track(playback_.chapter).start,
                              duration=trackDuration(),index] {
        TempoBlock block{index};
        mka_analyze(bytes(path),start,duration,index*16.,&block.analysis);
        return block;
    }));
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
    const int previousChapter = playback_.chapter;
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
    if (newAlbum || playback_.chapter != previousChapter) {
        tempoBlocks_ = {};
        chapterBpm_ = playable() ? tracks_.track(playback_.chapter).bpm : 0.;
    }
    detectTempo();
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
            refresh(true);
        }
        if (!stopping_ && pendingExtras_ && pendingExtrasVersion_ == extrasVersion_) {
            loadExtras(std::exchange(pendingExtras_, {}), std::exchange(pendingComment_, {}));
        }
    });
    job->setFuture(runInPool([snapshot = std::move(snapshot), comment = std::move(comment)] {
        Extras result;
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

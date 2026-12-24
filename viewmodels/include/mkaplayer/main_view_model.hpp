#pragma once

#include <mkaplayer/core.hpp>

#include <QAbstractTableModel>
#include <QImage>
#include <QList>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantMap>

#include <optional>
#include <array>

namespace mkaplayer {

QString clockText(double seconds);

class TrackModel final : public QAbstractTableModel {
    Q_OBJECT

public:
    explicit TrackModel(QObject* parent = nullptr);
    int rowCount(const QModelIndex& parent = {}) const override;
    int columnCount(const QModelIndex& parent = {}) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QVariant headerData(int section, Qt::Orientation orientation, int role) const override;
    void replace(native::Snapshot snapshot, int count);
    MkaChapter track(int row) const;

private:
    native::Snapshot snapshot_;
    int count_ = 0;
};

struct LaunchOptions {
    QString path, data, audioOutput;
    std::optional<double> seek;
    bool play = false;
    bool persistent = true;
};

struct Preferences {
    QString lastFolder;
    int skipSeconds = 10;
    bool exclusive = false;
    bool lyricsVisible = true;
    int speed = 1;
    int panelOpacity = 72;
    bool transitionLights = true;
    bool musicLights = true;
    bool musicCamera = true;
};

struct Playback {
    MkaState state = MKA_IDLE;
    int chapter = -1;
    double position = 0;
    double duration = 0;
    double volume = 100;
    bool muted = false;
};

struct Album {
    QString path, title, artist, date, genre;
    bool embeddedLyrics = false;
};

struct RecentAlbum {
    QString path, title;
    bool exists = false;
};

struct LyricRun {
    QString text;
    bool highlighted = false;
    bool operator==(const LyricRun&) const = default;
};

struct Lyric {
    QString plain;
    QList<LyricRun> runs;
    bool available = false;
    bool timed = false;
    bool operator==(const Lyric&) const = default;
};

class MainViewModel final : public QObject {
    Q_OBJECT

public:
    explicit MainViewModel(QObject* parent = nullptr);

    static QString applicationVersion();
    static constexpr int skipChoices[] = {5, 10, 15, 30, 60};
    void start(LaunchOptions options);
    void stop();
    void open(const QString& path);
    void closeAlbum();
    void togglePlay();
    void selectTrack(int row);
    void previous();
    void next();
    void skip(int direction);
    void seekWithinTrack(double fraction);
    void setVolume(double value);
    void adjustVolume(int delta);
    void toggleMute();
    void refreshRecent();
    void setSpeed(int index);
    void setPanelOpacity(int percent);
    void setTransitionLights(bool enabled);
    void setMusicLights(bool enabled);
    void setMusicCamera(bool enabled);
    void setSkipSeconds(int seconds);
    void setExclusive(bool enabled);
    void setLyricsVisible(bool visible);

    TrackModel* tracks() { return &tracks_; }
    const Playback& playback() const { return playback_; }
    MkaTempo tempoAt(double seconds) const;
    // Strongest current envelope in each band, with the original hit time.
    struct Pulse { double age = 0; float strength = 0; unsigned plate = 0; };
    std::array<Pulse,5> musicAt(double seconds) const;
    // Normalized activity across a phrase, independent of light visibility.
    struct Movement { double drive = 0, rotation = 0, lift = 0; };
    Movement movementAt(double seconds) const;
    MkaTempo tempo() const { return tempoAt(trackPosition()); }
    const Album& album() const { return album_; }
    QVariantMap settingsValues() const;
    const Preferences& preferences() const { return preferences_; }
    const QList<RecentAlbum>& recent() const { return recent_; }
    const Lyric& lyric() const { return lyric_; }
    const QImage& cover() const { return extras_.cover; }
    const QList<QPair<QString, QString>>& notes() const { return extras_.notes; }
    const QString& status() const { return status_; }
    const QString& format() const { return format_; }
    const QString& notice() const { return notice_; }
    bool playable() const;
    bool ready() const { return bool(player_); }
    bool recentLoading() const { return recentLoading_; }
    double trackPosition() const;
    double trackDuration() const;

signals:
    void preferencesChanged();
    void albumChanged();
    void playbackChanged();
    void extrasChanged();
    void lyricChanged();
    void recentChanged();
    void feedbackChanged();
    void stopped();

private:
    struct Span {
        QString text;
        std::optional<double> start;
    };
    struct Cue {
        QString text;
        double start, end;
        QList<Span> spans;
    };
    struct Extras {
        QImage cover;
        QList<QPair<QString, QString>> notes;
        QList<Cue> cues;
        QString plain, error;
    };

    struct AudioDetails {
        QString driver, codec, input, output;
        int sampleRate = 0, outputRate = 0, channels = 0;
        bool exclusive = false;
        bool operator==(const AudioDetails&) const = default;
    };

    void detectTempo();
    void refresh(bool force = false);
    bool updateFeedback(const MkaPlayback& state, bool contextChanged);
    QString describeAudio(const AudioDetails& audio) const;
    QString playbackNotice(const MkaPlayback& state) const;
    void action(MkaAction command, double value = 0);
    void updateLyric(double position, const QString& live);
    void loadExtras(native::Snapshot snapshot, QString comment);
    void setFailure(const QString& message);
    void savePreference(const QString& key, const QVariant& value);

    QTimer poll_;
    TrackModel tracks_;
    LaunchOptions options_;
    Preferences preferences_;
    native::Player player_;
    Playback playback_;
    struct TempoBlock {
        int index = -1;
        MkaAnalysis analysis{};
    };
    std::array<TempoBlock,2> tempoBlocks_{};
    double chapterBpm_ = 0;
    bool probing_ = false;
    Album album_;
    Lyric lyric_;
    Extras extras_;
    QList<RecentAlbum> recent_;
    QString status_, format_, notice_, storeNotice_;
    QString failure_;
    AudioDetails audioDetails_;
    MkaState feedbackState_ = MKA_IDLE;
    int feedbackEngineError_ = 0;
    bool feedbackSaveFailed_ = false;
    native::Snapshot pendingExtras_;
    QString pendingComment_;
    uint64_t revision_ = 0;
    uint64_t extrasVersion_ = 0;
    uint64_t pendingExtrasVersion_ = 0;
    uint64_t generation_ = 0;
    bool wasPlayable_ = false;
    bool starting_ = false, stopping_ = false, recentLoading_ = false, extrasLoading_ = false;
};

}

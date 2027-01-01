#pragma once

#include <sophia/canvas.hpp>
#include <sophia/core.hpp>

#include <QAbstractTableModel>
#include <QElapsedTimer>
#include <QImage>
#include <QList>
#include <QObject>
#include <QString>
#include <QTemporaryDir>
#include <QTimer>
#include <QVariantMap>

#include <optional>

namespace sophia {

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
    QStringList canvasArguments;
    bool play = false;
    bool persistent = true;
};

struct Preferences {
    QString lastFolder;
    int skipSeconds = 10;
    bool exclusive = false;
    bool lyricsVisible = true;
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

// What takes the place of the picture, or that it is there.
enum class Picture { NoAlbum, NoCues, Preparing, Shown, Failed };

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
    static bool acceptsAlbum(const QString& path);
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
    void setSkipSeconds(int seconds);
    void setExclusive(bool enabled);
    void setLyricsVisible(bool visible);

    // The native window the canvas draws in, its size, and whether anyone can see it.
    void setPicturePlace(quintptr window) { canvas_.setPlace(window); }
    void fitPicture() { canvas_.fit(); }
    void setPictureHidden(bool hidden) { canvas_.setHidden(hidden); }

    TrackModel* tracks() { return &tracks_; }
    const Playback& playback() const { return playback_; }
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
    Picture picture() const { return picture_; }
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
    void pictureChanged();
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
    struct Song {
        QString folder;
        double start, length;
    };
    struct Extras {
        QImage cover;
        QList<QPair<QString, QString>> notes;
        QList<Cue> cues;
        QString plain, error;
        QList<Song> songs;
        QString cueError;
        bool read = false;
    };

    struct AudioDetails {
        QString driver, codec, input, output;
        int sampleRate = 0, outputRate = 0, channels = 0;
        bool exclusive = false;
        bool operator==(const AudioDetails&) const = default;
    };

    void followSong();
    void updatePicture();
    void finishStopping();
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
    services::Canvas canvas_;
    Picture picture_ = Picture::NoAlbum;
    QTemporaryDir maps_;
    int song_ = -1;
    QElapsedTimer told_;
    double toldPosition_ = 0;
    bool toldRunning_ = false;
    int stopsLeft_ = 0;
    bool starting_ = false, stopping_ = false, recentLoading_ = false, extrasLoading_ = false;
};

}

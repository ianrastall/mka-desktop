#pragma once

#include <QByteArray>
#include <QElapsedTimer>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>

#include <atomic>
#include <memory>
#include <thread>

namespace mkaplayer::services {

class ProcessGroup;

// The program that draws the picture, in a window of its own inside one of ours. It is told the song
// and the time over its input. See canvases/README.md.
//
// No call here waits for the program: it may be busy or stuck. One that stops answering is ended and
// started again, and so is one that crashes.
class Canvas final : public QObject {
    Q_OBJECT

public:
    enum class State { Off, Starting, Drawing, Failed };
    Q_ENUM(State)

    explicit Canvas(QString program, QObject* parent = nullptr);
    ~Canvas() override;

    // The native window it draws in. Zero ends the program.
    void setPlace(quintptr window);
    // The place changed size.
    void fit();
    // A folder with a map.json. Empty leaves the program resting for the next song.
    void setSong(const QString& folder);
    // The song that comes after it, so that its picture is ready when it begins. Empty for none.
    void setNext(const QString& folder);
    // Where the song is as heard. The program counts on from there by itself.
    void setTime(double seconds, bool running);
    // Nothing is drawn while the picture is out of sight.
    void setHidden(bool hidden);
    // The folder for its logs and shader cache.
    void setData(const QString& folder) { data_ = folder; }
    void setArguments(const QStringList& arguments) { arguments_ = arguments; }
    void setPatience(int milliseconds) { patience_ = milliseconds; }
    // How long it may take to show a song without saying that it is at work.
    void setStartLimit(int milliseconds) { startLimit_ = milliseconds; }
    // How long it may be at work on one before that counts as a failure.
    void setWorkLimit(int milliseconds) { workLimit_ = milliseconds; }
    void stop();

    [[nodiscard]] State state() const { return state_; }
    [[nodiscard]] qint64 processId() const { return process_ ? process_->processId() : 0; }

    // For tests: a command as it is.
    void say(const QByteArray& command);

signals:
    void stateChanged();
    void stopped();

private:
    void start();
    void end();
    void keepKeys();
    void read();
    void gone();
    void look(quintptr window);
    void setState(State state);
    void sayTime();
    void saySong();
    void sayNext();
    void sayRest();

    QString program_, data_, song_, next_;
    QStringList arguments_;
    std::unique_ptr<QProcess> process_;
    std::unique_ptr<ProcessGroup> group_;
    std::jthread helper_;      // Takes in the window, then watches that it answers.
    QTimer deadline_;          // For starting and for closing.
    QElapsedTimer failing_;
    QElapsedTimer working_;    // Since the song was asked for.
    State state_ = State::Off;
    quintptr place_ = 0;
    quintptr window_ = 0;
    std::atomic<int> patience_ = 6000;
    int startLimit_ = 30000;
    int workLimit_ = 180000;
    int failures_ = 0;
    int run_ = 0;
    int askedWidth_ = 0, askedHeight_ = 0;
    double seconds_ = 0;
    QElapsedTimer told_;
    bool running_ = false, hidden_ = false, drawn_ = false, stopping_ = false;
};

}

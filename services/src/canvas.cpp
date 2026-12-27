#include <mkaplayer/canvas.hpp>

#include "process_group.hpp"

#include <QDir>
#include <QProcessEnvironment>

#include <condition_variable>
#include <mutex>
#include <utility>

#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

namespace mkaplayer::services {
namespace {

// From asking for a picture until it is on the screen, which is 66 to 79 ms
// (experiments/godot-window). It is asked for this much ahead.
constexpr double screenDelay = 0.073;
constexpr int closeLimit = 1000;
// More failures than this within a minute, and it stays off until the next song.
constexpr int mostFailures = 3;

HWND handle(quintptr window) { return reinterpret_cast<HWND>(window); }

}

Canvas::Canvas(QString program, QObject* parent)
    : QObject(parent)
    , program_(std::move(program))
{
    deadline_.setSingleShot(true);
    deadline_.callOnTimeout(this, [this] {
        if (group_) {
            group_->stop();
        }
    });
}

Canvas::~Canvas() { end(); }

void Canvas::setPlace(quintptr window)
{
    if (place_ == window) {
        return;
    }
    place_ = window;
    end();
    if (place_ && !song_.isEmpty()) {
        start();
    } else {
        setState(State::Off);
    }
}

void Canvas::setSong(const QString& folder)
{
    if (song_ == folder || stopping_) {
        return;
    }
    song_ = folder;
    if (song_.isEmpty()) {
        sayRest();
        setState(State::Off);
        return;
    }
    failures_ = 0;
    if (!process_) {
        start();
        return;
    }
    drawn_ = false;
    setState(State::Starting);
    saySong();
    sayRest();
}

void Canvas::setNext(const QString& folder)
{
    if (next_ != folder && !stopping_) {
        next_ = folder;
        sayNext();
    }
}

void Canvas::setTime(double seconds, bool running)
{
    seconds_ = seconds;
    running_ = running;
    told_.start();
    sayTime();
}

void Canvas::setHidden(bool hidden)
{
    if (hidden_ != hidden) {
        hidden_ = hidden;
        sayRest();
    }
}

void Canvas::stop()
{
    song_.clear();
    if (!process_) {
        emit stopped();
        return;
    }
    if (state_ != State::Drawing) { // Busy starting, it would not read a word for a second or two.
        end();
        setState(State::Off);
        emit stopped();
        return;
    }
    stopping_ = true;
    say("quit");
    process_->closeWriteChannel();
    deadline_.start(closeLimit);
}

void Canvas::say(const QByteArray& command)
{
    if (process_) {
        process_->write(command + '|');
    }
}

void Canvas::saySong()
{
    working_.start();
    say("song " + QDir::fromNativeSeparators(song_).toUtf8());
}

void Canvas::sayNext() { say("next " + QDir::fromNativeSeparators(next_).toUtf8()); }

void Canvas::sayTime()
{
    const double since = running_ && told_.isValid() ? double(told_.nsecsElapsed()) / 1e9 + screenDelay : 0;
    say("time " + QByteArray::number(seconds_ + since, 'f', 6) + (running_ ? " 1" : " 0"));
}

void Canvas::sayRest() { say(hidden_ || song_.isEmpty() ? "rest 1" : "rest 0"); }

void Canvas::setState(State state)
{
    if (state_ != state) {
        state_ = state;
        emit stateChanged();
    }
}

void Canvas::start()
{
    if (!place_ || song_.isEmpty() || stopping_) {
        return;
    }
    drawn_ = false;
    window_ = 0;
    askedWidth_ = askedHeight_ = 0;
    ++run_;
    process_ = std::make_unique<QProcess>();
    group_ = std::make_unique<ProcessGroup>(*process_);
    process_->setStandardErrorFile(QProcess::nullDevice());
    auto environment = QProcessEnvironment::systemEnvironment();
    environment.insert(QStringLiteral("APPDATA"), QDir::toNativeSeparators(data_));
    process_->setProcessEnvironment(environment);
    connect(process_.get(), &QProcess::readyReadStandardOutput, this, &Canvas::read);
    connect(process_.get(), &QProcess::finished, this, &Canvas::gone, Qt::QueuedConnection);
    connect(process_.get(), &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            QMetaObject::invokeMethod(this, &Canvas::gone, Qt::QueuedConnection);
        }
    });
    setState(State::Starting);
    LockSetForegroundWindow(LSFW_LOCK);
    process_->start(program_, QStringList { QStringLiteral("--wid"), QString::number(place_), QStringLiteral("--audio-driver"),
                                  QStringLiteral("Dummy"), QStringLiteral("--") } + arguments_);
    saySong();
    sayTime();
    sayRest();
    if (!failures_) { // The song to come may be what ended it. It is then left until it begins.
        sayNext();
    }
    deadline_.start(startLimit_);
}

// The program's window comes to the front when it opens, and the keys would go to it.
void Canvas::keepKeys()
{
    LockSetForegroundWindow(LSFW_UNLOCK);
    DWORD front = 0;
    GetWindowThreadProcessId(GetForegroundWindow(), &front);
    if (process_ && place_ && front == DWORD(process_->processId())) {
        SetForegroundWindow(GetAncestor(handle(place_), GA_ROOT));
    }
}

// At once, without a word to the program.
void Canvas::end()
{
    deadline_.stop();
    if (!process_) {
        return;
    }
    process_->disconnect(this);
    group_->stop();
    helper_ = {}; // Its calls to the window return now that the window is gone.
    process_->waitForFinished(1000);
    process_.reset();
    group_.reset();
    window_ = 0;
}

void Canvas::gone()
{
    if (!process_ || process_->state() != QProcess::NotRunning) {
        return;
    }
    end();
    if (std::exchange(stopping_, false)) {
        setState(State::Off);
        emit stopped();
        return;
    }
    if (song_.isEmpty()) {
        return;
    }
    if (!failing_.isValid() || failing_.elapsed() > 60000) {
        failing_.start();
        failures_ = 0;
    }
    if (++failures_ > mostFailures) {
        setState(State::Failed);
    } else {
        start();
    }
}

void Canvas::read()
{
    while (process_ && process_->canReadLine()) {
        const auto line = process_->readLine().trimmed();
        if (line.startsWith("open ")) {
            look(quintptr(line.mid(5).toLongLong()));
        } else if (line == "shown") {
            drawn_ = true;
            if (window_ && !song_.isEmpty()) {
                deadline_.stop();
                setState(State::Drawing);
            }
        } else if (line == "working") {
            // A long mix takes a while to lay out.
            if (working_.isValid() && working_.elapsed() > workLimit_ && !stopping_) {
                end();
                setState(State::Failed);
            } else if (deadline_.isActive() && !stopping_) {
                deadline_.start(startLimit_);
            }
        } else if (line.startsWith("error ")) {
            // It is well, but cannot draw this song.
            deadline_.stop();
            setState(State::Failed);
        } else if (line == "sized") {
            fit();
        }
    }
}

// Every call to the program's window waits until the program answers, so they are made on another thread.
void Canvas::look(quintptr window)
{
    helper_ = std::jthread([this, window, place = place_, here = GetCurrentThreadId(), run = run_, id = process_->processId()](std::stop_token stop) {
        const HWND canvas = handle(window);
        // Clicks and keys belong to the player: a disabled child passes them to the window it is in.
        EnableWindow(canvas, FALSE);
        const auto style = GetWindowLongPtrW(canvas, GWL_STYLE);
        SetWindowLongPtrW(canvas, GWL_STYLE,
            (style & ~LONG_PTR(WS_POPUP | WS_CAPTION | WS_THICKFRAME | WS_SYSMENU | WS_MINIMIZEBOX | WS_MAXIMIZEBOX)) | WS_CHILD | WS_VISIBLE);
        SetParent(canvas, handle(place));
        // Windows joins the input of a window and a child from another program, and then each waits for the
        // other. Apart again, a program that does not answer hardly holds up the player.
        AttachThreadInput(GetWindowThreadProcessId(canvas, nullptr), here, FALSE);
        SetWindowPos(canvas, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
        QMetaObject::invokeMethod(this, [this, window, run] {
            if (!process_ || run != run_) {
                return;
            }
            window_ = window;
            keepKeys();
            fit();
            if (drawn_ && !song_.isEmpty()) {
                deadline_.stop();
                setState(State::Drawing);
            }
        });

        const HANDLE program = OpenProcess(PROCESS_TERMINATE, FALSE, DWORD(id));
        std::mutex lock;
        std::condition_variable_any wake;
        std::unique_lock guard(lock);
        while (!wake.wait_for(guard, stop, std::chrono::milliseconds(500), [&] { return stop.stop_requested(); })) {
            DWORD_PTR answer = 0;
            SetLastError(ERROR_SUCCESS);
            if (!SendMessageTimeoutW(canvas, WM_NULL, 0, 0, SMTO_NORMAL, UINT(patience_.load()), &answer)) {
                if (GetLastError() == ERROR_TIMEOUT && program) {
                    TerminateProcess(program, 1);
                }
                break;
            }
        }
        if (program) {
            CloseHandle(program);
        }
    });
}

// Asks for one size at a time and never waits. Asking for every step of a resize would leave a slow
// program working through sizes that are long past.
void Canvas::fit()
{
    if (!window_) {
        return;
    }
    RECT is {};
    RECT place {};
    GetWindowRect(handle(window_), &is);
    GetClientRect(handle(place_), &place);
    const int width = is.right - is.left;
    const int height = is.bottom - is.top;
    if (askedWidth_ && (width != askedWidth_ || height != askedHeight_)) {
        return; // "sized" comes when it gets there.
    }
    POINT corner { is.left, is.top };
    ScreenToClient(handle(place_), &corner);
    if (place.right > 0 && place.bottom > 0 && (width != place.right || height != place.bottom || corner.x || corner.y)) {
        askedWidth_ = place.right;
        askedHeight_ = place.bottom;
        SetWindowPos(handle(window_), nullptr, 0, 0, place.right, place.bottom, SWP_ASYNCWINDOWPOS | SWP_NOZORDER | SWP_NOACTIVATE);
    }
}

}

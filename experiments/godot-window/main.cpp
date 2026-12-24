// A Qt window with a Godot canvas inside it, to measure what that costs. See README.md.
//
//   godot_window GODOT CANVASES SONG_FOLDER [--test [--short]] [--pictures FOLDER] [--joined] [--lead MS] [--canvas "GODOT OPTIONS"]
//
// CANVASES is empty for an exported canvas program, which carries its own.

#include <QApplication>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QHBoxLayout>
#include <QImage>
#include <QLabel>
#include <QListWidget>
#include <QMainWindow>
#include <QProcess>
#include <QPushButton>
#include <QScreen>
#include <QSlider>
#include <QTimer>
#include <QVBoxLayout>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <functional>
#include <mutex>
#include <thread>
#include <utility>
#include <vector>

#define NOMINMAX
#include <windows.h>

namespace {

// Song time from the machine's counter, readable from any thread.
class Clock {
public:
    double now() const
    {
        const std::scoped_lock guard(lock_);
        return base_ + seconds(counter() - since_) * speed_;
    }
    double speed() const
    {
        const std::scoped_lock guard(lock_);
        return speed_;
    }
    void set(double time, double speed)
    {
        const std::scoped_lock guard(lock_);
        base_ = time;
        speed_ = speed;
        since_ = counter();
    }
    static qint64 counter()
    {
        LARGE_INTEGER c;
        QueryPerformanceCounter(&c);
        return c.QuadPart;
    }
    static double seconds(qint64 ticks)
    {
        static const double rate = [] {
            LARGE_INTEGER f;
            QueryPerformanceFrequency(&f);
            return double(f.QuadPart);
        }();
        return double(ticks) / rate;
    }

private:
    mutable std::mutex lock_;
    double base_ = 0;
    double speed_ = 0;
    qint64 since_ = counter();
};

struct Spread {
    std::vector<double> values;
    void print(const char* what, const char* unit = "ms") const
    {
        if (values.empty()) {
            std::printf("%-34s nothing measured\n", what);
            return;
        }
        auto v = values;
        std::ranges::sort(v);
        std::printf("%-34s middle %.2f, 99%% under %.2f, least %.2f, most %.2f %s (%zu)\n", what, v[v.size() / 2],
            v[size_t(double(v.size() - 1) * 0.99)], v.front(), v.back(), unit, v.size());
    }
};

class Stage : public QWidget {
public:
    Stage()
    {
        setAttribute(Qt::WA_NativeWindow);
        setAttribute(Qt::WA_DontCreateNativeAncestors);
        setAutoFillBackground(true);
        setPalette(QPalette(Qt::black));
        setMinimumSize(320, 180);
    }
    HWND handle() const { return reinterpret_cast<HWND>(winId()); }
    std::function<void()> resized;
    int clicks = 0;

protected:
    void resizeEvent(QResizeEvent*) override
    {
        if (resized) {
            resized();
        }
    }
    void mousePressEvent(QMouseEvent*) override { ++clicks; }
};

class Window : public QMainWindow {
public:
    Window(QString godot, const QString& canvases, QString song)
        : more(canvases.isEmpty() ? QStringList() : QStringList { QStringLiteral("--path"), canvases, QStringLiteral("res://host.tscn") })
        , godot_(std::move(godot))
        , song_(std::move(song))
    {
        setWindowTitle(QStringLiteral("Godot in a Qt window"));
        auto* body = new QWidget;
        auto* across = new QHBoxLayout;
        stage = new Stage;
        across->addWidget(stage, 1);
        auto* list = new QListWidget;
        list->setFixedWidth(220);
        for (int i = 1; i <= 60; ++i) {
            list->addItem(QStringLiteral("Line %1").arg(i));
        }
        across->addWidget(list);
        auto* down = new QVBoxLayout(body);
        down->addLayout(across, 1);
        auto* controls = new QHBoxLayout;
        play_ = new QPushButton(QStringLiteral("Pause"));
        slider_ = new QSlider(Qt::Horizontal);
        slider_->setRange(0, 160);
        controls->addWidget(play_);
        controls->addWidget(slider_, 1);
        down->addLayout(controls);
        setCentralWidget(body);
        resize(1280, 800);

        connect(play_, &QPushButton::clicked, this, [this] { set(clock.now(), clock.speed() > 0 ? 0 : 1); });
        connect(slider_, &QSlider::sliderMoved, this, [this](int at) { set(at, clock.speed()); });
        stage->resized = [this] { fit(); };
        // The canvas counts on by itself. This keeps it right if the player's clock drifts.
        tell_.callOnTimeout(this, [this] {
            say(time());
            if (!slider_->isSliderDown()) {
                slider_->setValue(int(clock.now()));
            }
        });
        tell_.start(250);
    }
    ~Window() override { stop(); }

    void start()
    {
        opened = readied = drawn = 0;
        child = nullptr;
        asked_ = {};
        began.start();
        process = new QProcess(this);
        process->setProcessChannelMode(QProcess::ForwardedErrorChannel);
        connect(process, &QProcess::readyReadStandardOutput, this, &Window::read);
        process->start(godot_, more + QStringList { QStringLiteral("--wid"), QString::number(qulonglong(stage->handle())),
                                          QStringLiteral("--audio-driver"), QStringLiteral("Dummy"), QStringLiteral("--"), QStringLiteral("--patch") });
        say("song " + song_.toUtf8());
        say(time());
        say("report 1");
    }
    void stop()
    {
        if (process) {
            process->disconnect(this);
            close();
            delete process;
            process = nullptr;
        }
    }
    // Keeps answering messages meanwhile: the canvas cannot close its window while its parent stands still.
    bool close()
    {
        process->closeWriteChannel();
        QElapsedTimer t;
        t.start();
        while (process->state() != QProcess::NotRunning && t.elapsed() < 3000) {
            QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
        }
        const bool closed = process->state() == QProcess::NotRunning;
        if (!closed) {
            process->kill();
            process->waitForFinished(1000);
        }
        return closed;
    }
    void say(const QByteArray& what)
    {
        if (process) {
            process->write(what + '|');
        }
    }
    void set(double at, double speed)
    {
        clock.set(at, speed);
        say(time());
        play_->setText(speed > 0 ? QStringLiteral("Pause") : QStringLiteral("Play"));
    }
    // A picture reaches the screen a fixed while after it is asked for, so ask that much ahead.
    QByteArray time() const { return "time " + QByteArray::number(clock.now() + lead * clock.speed(), 'f', 6) + ' ' + QByteArray::number(clock.speed()); }
    // Asks for one size at a time and never waits. Asking for every step of a resize would leave a slow
    // canvas working through sizes that are long past.
    void fit()
    {
        if (!child) {
            return;
        }
        RECT is;
        GetWindowRect(child, &is);
        const SIZE size { is.right - is.left, is.bottom - is.top };
        if (asked_.cx && (size.cx != asked_.cx || size.cy != asked_.cy)) {
            return;
        }
        RECT r;
        GetClientRect(stage->handle(), &r);
        asked_ = { r.right, r.bottom };
        if (size.cx != r.right || size.cy != r.bottom || !fits()) {
            SetWindowPos(child, nullptr, 0, 0, r.right, r.bottom, SWP_ASYNCWINDOWPOS | SWP_NOZORDER | SWP_NOACTIVATE);
        }
    }
    bool fits() const
    {
        RECT a;
        RECT b;
        GetWindowRect(stage->handle(), &a);
        GetWindowRect(child, &b);
        return EqualRect(&a, &b);
    }

    QStringList more;
    bool joined = false;
    double lead = 0;
    Clock clock;
    Stage* stage;
    QProcess* process = nullptr;
    HWND child = nullptr;
    QElapsedTimer began;
    qint64 opened = 0;
    qint64 readied = 0;
    qint64 drawn = 0;
    QByteArray readyLine;
    Spread behind; // How far what is drawn is from the clock, when the player hears of it.
    Spread frame;
    double last = 0;

private:
    void read()
    {
        while (process->canReadLine()) {
            const auto line = process->readLine().trimmed();
            if (line.startsWith("drew ")) {
                const auto parts = line.split(' ');
                last = parts[1].toDouble();
                fit();
                if (!drawn) {
                    drawn = began.elapsed();
                }
                behind.values.push_back((clock.now() + lead * clock.speed() - last) * 1000);
                frame.values.push_back(parts[2].toDouble());
            } else if (line.startsWith("open ")) {
                opened = began.elapsed();
                adopt(reinterpret_cast<HWND>(line.mid(5).toLongLong()));
            } else if (line.startsWith("ready ")) {
                readied = began.elapsed();
                readyLine = line;
            } else if (!line.isEmpty()) {
                std::printf("  canvas: %s\n", line.constData());
            }
        }
    }
    // Each call here waits for the canvas, which is busy starting, so none is made on the player's own thread.
    void adopt(HWND canvas)
    {
        const HWND place = stage->handle();
        const DWORD here = GetCurrentThreadId();
        adopting_ = std::jthread([this, canvas, place, here] {
            const auto style = GetWindowLongPtrW(canvas, GWL_STYLE);
            SetWindowLongPtrW(canvas, GWL_STYLE, (style & ~LONG_PTR(WS_POPUP | WS_CAPTION | WS_THICKFRAME | WS_SYSMENU)) | WS_CHILD | WS_VISIBLE);
            SetParent(canvas, place);
            if (!joined) {
                // Windows joins the input of a window and a child from another program, and then each waits
                // for the other. Apart again, a canvas that does not answer hardly holds up the player.
                AttachThreadInput(GetWindowThreadProcessId(canvas, nullptr), here, FALSE);
            }
            // Clicks and keys belong to the player: a disabled child passes them to the window it is in.
            EnableWindow(canvas, FALSE);
            SetWindowPos(canvas, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
            QMetaObject::invokeMethod(this, [this, canvas] {
                child = canvas;
                fit();
            });
        });
    }

    QString godot_;
    QString song_;
    QPushButton* play_;
    QSlider* slider_;
    QTimer tell_;
    SIZE asked_ {};
    std::jthread adopting_;
};

void wait(int ms)
{
    QEventLoop loop;
    QTimer::singleShot(ms, Qt::PreciseTimer, &loop, &QEventLoop::quit);
    loop.exec();
}

// The longest time the player's own event loop stood still.
class Stalls {
public:
    Stalls()
    {
        timer_.setTimerType(Qt::PreciseTimer);
        timer_.callOnTimeout([this] {
            longest_ = std::max(longest_, double(since_.nsecsElapsed()) / 1e6);
            since_.start();
        });
        since_.start();
        timer_.start(4);
    }
    double take()
    {
        longest_ = std::max(longest_, double(since_.nsecsElapsed()) / 1e6);
        since_.start();
        return std::exchange(longest_, 0);
    }

private:
    QTimer timer_;
    QElapsedTimer since_;
    double longest_ = 0;
};

int failed = 0;

void check(bool ok, const char* what)
{
    std::printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    failed += !ok;
}

// Watches the corner of the canvas on the real screen turn white and black every half second of the
// song, and says how late each change is seen.
Spread watch(const Window& w, int ms)
{
    Spread late;
    POINT corner { 20, 20 };
    ClientToScreen(w.stage->handle(), &corner);
    check(WindowFromPoint(corner) == w.stage->handle(), "nothing covers the canvas while the screen is watched");
    std::jthread eye([&](std::stop_token stop) {
        POINT p { 20, 20 };
        ClientToScreen(w.stage->handle(), &p);
        const HDC screen = GetDC(nullptr);
        int before = -1;
        while (!stop.stop_requested()) {
            const int white = GetGValue(GetPixel(screen, p.x, p.y)) > 128;
            const double now = w.clock.now();
            if (before >= 0 && white != before) {
                late.values.push_back((now - std::round((now - 0.05) * 2) / 2) * 1000);
            }
            before = white;
        }
        ReleaseDC(nullptr, screen);
    });
    wait(ms);
    eye.request_stop();
    eye.join();
    return late;
}

// Of this window alone, whatever else is on the screen.
void picture(const Window& w, const QString& folder, const char* name)
{
    if (folder.isEmpty()) {
        return;
    }
    const auto top = reinterpret_cast<HWND>(w.winId());
    RECT r;
    GetWindowRect(top, &r);
    const HDC screen = GetDC(nullptr);
    const HDC paper = CreateCompatibleDC(screen);
    const HBITMAP bitmap = CreateCompatibleBitmap(screen, r.right - r.left, r.bottom - r.top);
    const auto old = SelectObject(paper, bitmap);
    PrintWindow(top, paper, PW_RENDERFULLCONTENT);
    SelectObject(paper, old);
    QImage::fromHBITMAP(bitmap).save(folder + QLatin1Char('/') + QLatin1String(name));
    DeleteObject(bitmap);
    DeleteDC(paper);
    ReleaseDC(nullptr, screen);
}

void test(Window& w, const QString& pictures)
{
    Stalls stalls;
    for (int i = 0; i < 300 && !(w.drawn && w.child); ++i) {
        wait(50);
    }
    check(w.drawn != 0, "the canvas draws in the window");
    if (!w.drawn) {
        return;
    }
    std::printf("Start: window after %lld ms, song ready after %lld ms (%s), first picture after %lld ms\n", w.opened, w.readied, w.readyLine.constData(), w.drawn);
    std::printf("Player's longest stall while the canvas started: %.1f ms\n", stalls.take());
    wait(1500);
    picture(w, pictures, "playing.png");
    wait(300);
    check(w.fits(), "the canvas fills its place");

    w.behind = w.frame = {};
    stalls.take();
    const auto late = watch(w, 8000);
    w.frame.print("Frame");
    w.behind.print("Told the player, behind the clock");
    late.print("Seen on the screen, behind the clock");
    std::printf("Screen: %.0f Hz. Player's longest stall while playing: %.1f ms\n", w.screen()->refreshRate(), stalls.take());

    const auto asked = QCoreApplication::arguments();
    if (asked.contains(QStringLiteral("--short"))) {
        return;
    }

    int wrong = 0;
    w.frame = {};
    for (int i = 0; i < 90; ++i) {
        const double a = i * 0.14;
        w.resize(1100 + int(260 * std::sin(a)), 700 + int(120 * std::cos(a)));
        wait(33);
        wrong += !w.fits();
    }
    wait(300);
    w.frame.print("Frame while resizing");
    std::printf("Resizing: %d of 90 steps not filled after 33 ms. Player's longest stall: %.1f ms\n", wrong, stalls.take());
    check(w.fits(), "it fills its place after resizing");

    w.showFullScreen();
    wait(1200);
    check(w.fits(), "it fills its place full screen");
    w.frame = {};
    wait(3000);
    w.frame.print("Frame, full screen");
    watch(w, 4000).print("Seen on the screen, full screen");
    picture(w, pictures, "full.png");
    w.showNormal();
    w.resize(1280, 800);
    wait(500);
    w.showMinimized();
    wait(800);
    w.showNormal();
    w.frame = {};
    wait(800);
    check(w.frame.values.size() > 20 && w.fits(), "it goes on after being minimized");

    w.set(100, w.clock.speed());
    wait(150);
    check(std::abs(w.last - w.lead - w.clock.now()) < 0.05, "it jumps to another place within 150 ms");
    w.set(100, 0);
    wait(200);
    const double held = w.last;
    wait(300);
    check(held == 100 && w.last == 100, "it stands still when paused");

    // The point under the canvas gets a click meant for the player.
    POINT p { 200, 200 };
    ClientToScreen(w.stage->handle(), &p);
    const HWND under = WindowFromPoint(p);
    std::printf("Clicks on the canvas go to %s\n", under == w.stage->handle() ? "the player" : under == w.child ? "the canvas" : "another window");
    check(under == w.stage->handle(), "clicks on the canvas reach the player");
    w.set(20, 1);
    wait(300);

    stalls.take();
    w.say("hang 3000");
    wait(500);
    for (int i = 0; i < 40; ++i) {
        w.resize(1280 - i * 4, 800 - i * 2);
        wait(33);
    }
    std::printf("Canvas not answering for 3 s, window resized meanwhile. Player's longest stall: %.1f ms\n", stalls.take());
    const auto timed = [](const char* what, auto&& call) {
        QElapsedTimer t;
        t.start();
        call();
        std::printf("  %s: %.1f ms\n", what, double(t.nsecsElapsed()) / 1e6);
    };
    timed("raise", [&] { w.raise(); });
    timed("paint", [&] { w.repaint(); });
    wait(200);
    std::printf("Player brought to the front meanwhile. Longest stall: %.1f ms\n", stalls.take());
    wait(1800);
    check(w.fits(), "it catches up after not answering");

    stalls.take();
    w.process->kill();
    wait(500);
    check(w.process->state() == QProcess::NotRunning && !IsWindow(w.child), "the canvas can crash and the player stays");
    w.stop();
    picture(w, pictures, "gone.png");
    w.start();
    for (int i = 0; i < 300 && !(w.drawn && w.child); ++i) {
        wait(50);
    }
    std::printf("Started again: first picture after %lld ms. Player's longest stall: %.1f ms\n", w.drawn, stalls.take());
    check(w.drawn != 0, "and the canvas can be started again");
    check(w.close() && w.process->exitCode() == 0, "the canvas closes when the player lets go");
    std::puts(failed ? "Some checks failed" : "All passed");
}

}

int main(int argc, char* argv[])
{
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    QApplication app(argc, argv);
    const auto args = app.arguments();
    if (args.size() < 4) {
        std::puts("godot_window GODOT CANVASES SONG_FOLDER [--test] [--pictures FOLDER]");
        return 2;
    }
    Window w(args[1], args[2], args[3]);
    w.joined = args.contains(QStringLiteral("--joined"));
    if (const auto at = args.indexOf(QStringLiteral("--lead")); at > 0) {
        w.lead = args.value(at + 1).toDouble() / 1000;
    }
    if (const auto at = args.indexOf(QStringLiteral("--canvas")); at > 0) {
        w.more += args.value(at + 1).split(QLatin1Char(' '), Qt::SkipEmptyParts);
    }
    if (args.contains(QStringLiteral("--test"))) {
        // Over other windows, to be seen by the test, but never taking the keyboard from anyone.
        w.setWindowFlags(w.windowFlags() | Qt::WindowStaysOnTopHint | Qt::WindowDoesNotAcceptFocus);
        w.setAttribute(Qt::WA_ShowWithoutActivating);
    }
    w.show();
    w.clock.set(20, 1);
    w.start();
    if (args.contains(QStringLiteral("--test"))) {
        const auto at = args.indexOf(QStringLiteral("--pictures"));
        QTimer::singleShot(0, &w, [&, at] {
            test(w, at > 0 ? args.value(at + 1) : QString());
            app.exit(failed ? 1 : 0);
        });
    }
    return app.exec();
}

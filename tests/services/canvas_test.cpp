#include <mkaplayer/canvas.hpp>

#include <catch2/catch_session.hpp>
#include <catch2/catch_test_macros.hpp>

#include <QCoreApplication>
#include <QElapsedTimer>
#include <QFile>
#include <QSize>
#include <QStringList>
#include <QTemporaryDir>

#include <functional>

#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

using mkaplayer::services::Canvas;
using State = Canvas::State;

namespace {

bool until(const std::function<bool()>& done, int limit = 10000)
{
    QElapsedTimer time;
    time.start();
    while (!done()) {
        if (time.elapsed() > limit) {
            return false;
        }
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
    }
    return true;
}

// A canvas in a window that is never shown.
struct Setup {
    QTemporaryDir folder;
    HWND place = CreateWindowExW(0, L"STATIC", L"", WS_POPUP | WS_CLIPCHILDREN, 0, 0, 640, 360, nullptr, nullptr, nullptr, nullptr);
    Canvas canvas { QStringLiteral(FAKE_CANVAS) };

    Setup()
    {
        canvas.setData(folder.path());
        canvas.setArguments({ QStringLiteral("--log"), folder.filePath(QStringLiteral("log.txt")) });
        canvas.setPlace(quintptr(place));
    }
    ~Setup()
    {
        canvas.setPlace(0);
        DestroyWindow(place);
    }
    QStringList told() const
    {
        QFile file(folder.filePath(QStringLiteral("log.txt")));
        return file.open(QIODevice::ReadOnly | QIODevice::Text) ? QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts) : QStringList();
    }
    HWND child() const { return GetWindow(place, GW_CHILD); }
    QSize size() const
    {
        RECT r {};
        GetClientRect(child(), &r);
        return { int(r.right), int(r.bottom) };
    }
};

}

TEST_CASE("It draws in its place and is told the song and the time")
{
    Setup s;
    CHECK(s.canvas.state() == State::Off);
    s.canvas.setSong(QStringLiteral("C:\\songs\\one"));
    CHECK(s.canvas.state() == State::Starting);
    s.canvas.setTime(12, false);
    REQUIRE(until([&] { return s.canvas.state() == State::Drawing; }));
    REQUIRE(until([&] { return s.size() == QSize(640, 360); }));
    CHECK_FALSE(IsWindowEnabled(s.child()));
    REQUIRE(until([&] { return s.told().contains(QStringLiteral("time 12.000000 0")); }));
    CHECK(s.told().contains(QStringLiteral("song C:/songs/one")));

    // Playing, the time is asked for ahead by what the screen takes.
    s.canvas.setTime(20, true);
    REQUIRE(until([&] { return s.told().last().startsWith(QStringLiteral("time 20.07")); }));
    CHECK(s.told().last().endsWith(QStringLiteral(" 1")));

    SetWindowPos(s.place, nullptr, 0, 0, 800, 450, SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
    s.canvas.fit();
    CHECK(until([&] { return s.size() == QSize(800, 450); }));

    s.canvas.setHidden(true);
    CHECK(until([&] { return s.told().last() == QStringLiteral("rest 1"); }));
    s.canvas.setHidden(false);
    CHECK(until([&] { return s.told().last() == QStringLiteral("rest 0"); }));
    const auto id = s.canvas.processId();
    s.canvas.setSong({});
    CHECK(s.canvas.state() == State::Off);
    CHECK(until([&] { return s.told().last() == QStringLiteral("rest 1"); }));
    s.canvas.setSong(QStringLiteral("two"));
    CHECK(until([&] { return s.canvas.state() == State::Drawing; }));
    CHECK(s.canvas.processId() == id);

    bool stopped = false;
    QObject::connect(&s.canvas, &Canvas::stopped, [&] { stopped = true; });
    s.canvas.stop();
    CHECK(until([&] { return stopped; }, 2500));
    CHECK(s.told().last() == QStringLiteral("quit"));
    CHECK(s.canvas.processId() == 0);
}

TEST_CASE("It is told which song comes next, and one that ends it does not take this one along")
{
    Setup s;
    s.canvas.setNext(QStringLiteral("C:\\songs\\two"));
    CHECK(s.canvas.processId() == 0);
    s.canvas.setSong(QStringLiteral("one"));
    REQUIRE(until([&] { return s.told().contains(QStringLiteral("next C:/songs/two")); }));
    CHECK(s.told().indexOf(QStringLiteral("song one")) < s.told().indexOf(QStringLiteral("next C:/songs/two")));
    REQUIRE(until([&] { return s.canvas.state() == State::Drawing; }));

    s.canvas.setNext(QStringLiteral("crash"));
    REQUIRE(until([&] { return s.told().count(QStringLiteral("song one")) == 2; }));
    REQUIRE(until([&] { return s.canvas.state() == State::Drawing; }));
    CHECK(s.told().count(QStringLiteral("next crash")) == 1);
    s.canvas.setNext(QStringLiteral("three"));
    CHECK(until([&] { return s.told().contains(QStringLiteral("next three")); }));
}

TEST_CASE("A program that stops answering is ended and started again")
{
    Setup s;
    s.canvas.setPatience(300);
    s.canvas.setSong(QStringLiteral("hang"));
    REQUIRE(until([&] { return s.told().count(QStringLiteral("song hang")) == 2; }));
    s.canvas.setSong(QStringLiteral("one"));
    CHECK(until([&] { return s.canvas.state() == State::Drawing && s.told().contains(QStringLiteral("song one")); }));
}

TEST_CASE("One that is at work on a long song is given the time")
{
    Setup s;
    s.canvas.setStartLimit(700);
    s.canvas.setSong(QStringLiteral("slow"));
    REQUIRE(until([&] { return s.canvas.state() == State::Drawing; }));
    CHECK(s.told().count(QStringLiteral("song slow")) == 1);
}

TEST_CASE("One that never gets done is given up until another song")
{
    Setup s;
    s.canvas.setWorkLimit(300);
    s.canvas.setSong(QStringLiteral("slow"));
    REQUIRE(until([&] { return s.canvas.state() == State::Failed; }));
    CHECK(s.canvas.processId() == 0);
    CHECK(s.told().count(QStringLiteral("song slow")) == 1);
    s.canvas.setSong(QStringLiteral("one"));
    CHECK(until([&] { return s.canvas.state() == State::Drawing; }));
}

TEST_CASE("One that says nothing for too long is started again")
{
    Setup s;
    s.canvas.setStartLimit(700);
    s.canvas.setSong(QStringLiteral("silent"));
    CHECK(until([&] { return s.told().count(QStringLiteral("song silent")) == 2; }));
}

TEST_CASE("One that keeps crashing stays off until another song")
{
    Setup s;
    s.canvas.setSong(QStringLiteral("crash"));
    REQUIRE(until([&] { return s.canvas.state() == State::Failed; }));
    CHECK(s.told().count(QStringLiteral("song crash")) == 4);
    s.canvas.setSong(QStringLiteral("one"));
    CHECK(until([&] { return s.canvas.state() == State::Drawing; }));
}

TEST_CASE("A song it cannot draw does not end it")
{
    Setup s;
    s.canvas.setSong(QStringLiteral("bad"));
    REQUIRE(until([&] { return s.canvas.state() == State::Failed; }));
    const auto id = s.canvas.processId();
    CHECK(id != 0);
    s.canvas.setSong(QStringLiteral("one"));
    CHECK(until([&] { return s.canvas.state() == State::Drawing; }));
    CHECK(s.canvas.processId() == id);
}

TEST_CASE("A missing program is a failure and nothing worse")
{
    Canvas canvas(QStringLiteral("C:/no such program.exe"));
    const HWND place = CreateWindowExW(0, L"STATIC", L"", WS_POPUP, 0, 0, 64, 64, nullptr, nullptr, nullptr, nullptr);
    canvas.setPlace(quintptr(place));
    canvas.setSong(QStringLiteral("one"));
    CHECK(until([&] { return canvas.state() == State::Failed; }));
    bool stopped = false;
    QObject::connect(&canvas, &Canvas::stopped, [&] { stopped = true; });
    canvas.stop();
    CHECK(stopped);
    canvas.setPlace(0);
    DestroyWindow(place);
}

int main(int argc, char* argv[])
{
    QCoreApplication app(argc, argv);
    return Catch::Session().run(argc, argv);
}

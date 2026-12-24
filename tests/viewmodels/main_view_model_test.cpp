#include <mkaplayer/main_view_model.hpp>

#include <catch2/catch_session.hpp>
#include <catch2/catch_test_macros.hpp>

#include <QCoreApplication>
#include <QDataStream>
#include <QFile>
#include <QEventLoop>
#include <QTemporaryDir>
#include <QTimer>

using namespace mkaplayer;

TEST_CASE("Playback starts asynchronously with an empty store")
{
    QTemporaryDir directory;
    REQUIRE(directory.isValid());
    MainViewModel model;
    REQUIRE_FALSE(model.ready());
    REQUIRE(model.tracks()->rowCount() == 0);

    QEventLoop wait;
    QObject::connect(&model, &MainViewModel::feedbackChanged, &wait, [&] {
        if (model.ready() || !model.notice().isEmpty()) wait.quit();
    });
    QTimer::singleShot(10000, &wait, &QEventLoop::quit);
    LaunchOptions options;
    options.data = directory.path();
    options.audioOutput = QStringLiteral("null");
    options.persistent = false;
    model.start(options);
    wait.exec();
    const auto started = model.ready();
    const auto message = model.notice().toStdString();
    CHECK(model.preferences().panelOpacity == 72);
    model.setPanelOpacity(0);
    CHECK(model.preferences().panelOpacity == 45);
    model.setPanelOpacity(101);
    CHECK(model.preferences().panelOpacity == 100);
    model.setPanelOpacity(68);
    CHECK(model.preferences().panelOpacity == 68);

    QEventLoop stopped;
    QObject::connect(&model, &MainViewModel::stopped, &stopped, &QEventLoop::quit);
    model.stop();
    QTimer::singleShot(10000, &stopped, &QEventLoop::quit);
    if (started) stopped.exec();

    INFO(message);
    REQUIRE(started);
    REQUIRE_FALSE(model.playable());
}

TEST_CASE("Position updates leave stable playback feedback alone")
{
    QTemporaryDir directory;
    REQUIRE(directory.isValid());
    QFile file(directory.filePath(QStringLiteral("beat.wav")));
    REQUIRE(file.open(QIODevice::WriteOnly));
    QByteArray samples(8000 * 2 * 16, char(0));
    // Short 120 BPM percussion ticks also exercise the background decoder.
    for (int i=0; i<32; ++i)
        for (int j=0; j<160; ++j)
            samples[i*8000+2*j+1] = char((j%8<4 ? 60 : -60));
    QDataStream wave(&file);
    wave.setByteOrder(QDataStream::LittleEndian);
    wave.writeRawData("RIFF", 4);
    wave << quint32(36 + samples.size());
    wave.writeRawData("WAVEfmt ", 8);
    wave << quint32(16) << quint16(1) << quint16(1) << quint32(8000) << quint32(16000) << quint16(2) << quint16(16);
    wave.writeRawData("data", 4);
    wave << quint32(samples.size());
    wave.writeRawData(samples.constData(), int(samples.size()));
    REQUIRE(wave.status() == QDataStream::Ok);
    file.close();

    MainViewModel model;
    QEventLoop playing;
    int positionUpdates = 0;
    int repeatedFeedback = 0;
    QStringList lastFeedback;
    QObject::connect(&model, &MainViewModel::feedbackChanged, &playing, [&] {
        const QStringList feedback{model.status(), model.format(), model.notice()};
        if (model.playback().state == MKA_PLAYING && lastFeedback == feedback) ++repeatedFeedback;
        lastFeedback = feedback;
    });
    QObject::connect(&model, &MainViewModel::playbackChanged, &playing, [&] {
        if (model.playback().state == MKA_PLAYING && model.playback().position > 0.0) ++positionUpdates;
        if (model.playback().position >= 1.20) playing.quit();
    });
    QTimer::singleShot(10000, &playing, &QEventLoop::quit);
    LaunchOptions options;
    options.path = file.fileName();
    options.data = directory.path();
    options.audioOutput = QStringLiteral("null");
    options.persistent = false;
    options.play = true;
    model.start(options);
    playing.exec();
    const auto grid = model.tempo();
    const auto peak = [](const auto& pulses) {
        float level = 0;
        for (const auto& p : pulses) level = std::max(level,p.strength);
        return level;
    };
    CHECK(model.preferences().musicLights);
    CHECK(peak(model.musicAt(.5))>.4f);
    CHECK(peak(model.musicAt(.47))<peak(model.musicAt(.5)));
    CHECK(peak(model.musicAt(16.))==0.f);
    CHECK(model.preferences().musicCamera);
    auto motion=model.movementAt(1.);
    CHECK(motion.drive>0.);
    CHECK(motion.rotation>0.);
    CHECK(model.movementAt(16.).drive==0.);
    model.setMusicLights(false);
    CHECK(model.movementAt(1.).drive==motion.drive);
    model.setMusicCamera(false);
    CHECK(model.movementAt(1.).drive==0.);
    model.setMusicCamera(true);
    CHECK(model.movementAt(1.).rotation==motion.rotation);
    CHECK(peak(model.musicAt(.5))==0.f);
    model.setMusicLights(true);
    CHECK(peak(model.musicAt(.5))>.4f);

    QEventLoop stopped;
    bool stopFinished = false;
    QObject::connect(&model, &MainViewModel::stopped, &stopped, [&] {
        stopFinished = true;
        stopped.quit();
    });
    model.stop();
    if (!stopFinished) {
        QTimer::singleShot(10000, &stopped, &QEventLoop::quit);
        stopped.exec();
    }
    CHECK(stopFinished);
    CHECK(grid.period>.499);
    CHECK(grid.period<.501);
    CHECK(positionUpdates > 1);
    CHECK(repeatedFeedback == 0);
}

TEST_CASE("Track times retain hours and pad seconds")
{
    REQUIRE(clockText(-1) == QStringLiteral("0:00"));
    REQUIRE(clockText(65.9) == QStringLiteral("1:05"));
    REQUIRE(clockText(3601) == QStringLiteral("1:00:01"));
}

int main(int argc, char* argv[])
{
    QCoreApplication app(argc, argv);
    return Catch::Session().run(argc, argv);
}

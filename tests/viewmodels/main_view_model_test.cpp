#include <sophia/main_view_model.hpp>

#include <catch2/catch_session.hpp>
#include <catch2/catch_test_macros.hpp>

#include <QCoreApplication>
#include <QDataStream>
#include <QFile>
#include <QEventLoop>
#include <QTemporaryDir>
#include <QTimer>

using namespace sophia;

TEST_CASE("Only Sophia albums can be opened")
{
    CHECK(MainViewModel::acceptsAlbum(QStringLiteral("C:/Music/Album.SoFi")));
    CHECK_FALSE(MainViewModel::acceptsAlbum(QStringLiteral("Album.strophe")));
    CHECK_FALSE(MainViewModel::acceptsAlbum(QStringLiteral("Album.mka")));
    CHECK_FALSE(MainViewModel::acceptsAlbum(QStringLiteral("Album.sofi.wav")));
    CHECK_FALSE(MainViewModel::acceptsAlbum(QStringLiteral(".sofi")));
}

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
    QFile file(directory.filePath(QStringLiteral("beat.sofi")));
    REQUIRE(file.open(QIODevice::WriteOnly));
    QByteArray samples(8000 * 2 * 16, char(0));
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

    // Cue data for the first eight of its sixteen seconds. There is no window here for a canvas to draw in.
    QFile cues(directory.filePath(QStringLiteral("beat.cues.json")));
    REQUIRE(cues.open(QIODevice::WriteOnly));
    cues.write(R"({"format":"mka-cues","version":0,"duration":16,"songs":[{"start":0,"map":{"length":8,"measures":[0,2,4,6]}}]})");
    cues.close();

    MainViewModel model;
    CHECK(model.picture() == Picture::NoAlbum);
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
    const auto withCues = model.picture();
    model.seekWithinTrack(0.9);
    QEventLoop moved;
    QTimer::singleShot(500, &moved, &QEventLoop::quit);
    moved.exec();
    const auto withoutCues = model.picture();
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
    CHECK(withCues == Picture::Preparing);
    CHECK(withoutCues == Picture::NoCues);
    CHECK(model.notice().isEmpty());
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

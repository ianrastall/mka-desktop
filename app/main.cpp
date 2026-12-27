#include "main_window.hpp"

#include <mkaplayer/main_view_model.hpp>

#include <titania/application.hpp>

#include <QApplication>
#include <QCommandLineParser>
#include <QCryptographicHash>
#include <QDir>
#include <QFileInfo>
#include <QLocalServer>
#include <QLocalSocket>
#include <QSettings>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTimer>

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

#include <algorithm>
#include <cmath>
#include <memory>
#include <string_view>

namespace {

// The app was called this until 0.8.1. The saved positions are still kept under that name, as the core has it too
// (core/domain/src/lib.rs).
const auto formerName = QStringLiteral("MKA Desktop");

// Its settings are taken over once, before the theme reads the accent among them.
void keepSettings()
{
    const auto own = [](const QSettings& settings) {
        auto keys = settings.allKeys();
        keys.removeIf([](const QString& key) { return key.startsWith(QStringLiteral("Capabilities/")); }); // Setup's.
        return keys;
    };
    QSettings current(QStringLiteral("Titania"), QStringLiteral("Strophe"));
    current.setFallbacksEnabled(false);
    if (!own(current).isEmpty()) return;
    QSettings former(QStringLiteral("Titania"), formerName);
    former.setFallbacksEnabled(false);
    for (const auto& key : own(former)) current.setValue(key, former.value(key));
}

class SessionLock {
public:
    explicit SessionLock(const QString& key)
    {
        const auto mutex = QStringLiteral("Local\\MkaDesktop.") + key;
        handle_ = CreateMutexW(nullptr, FALSE, reinterpret_cast<LPCWSTR>(mutex.utf16()));
        primary_ = handle_ && GetLastError() != ERROR_ALREADY_EXISTS;
    }

    ~SessionLock()
    {
        if (handle_) CloseHandle(handle_);
    }

    SessionLock(const SessionLock&) = delete;
    SessionLock& operator=(const SessionLock&) = delete;
    bool primary() const { return primary_; }

private:
    HANDLE handle_ = nullptr;
    bool primary_ = false;
};

bool forwardLaunch(const QString& key, const QString& path)
{
    QLocalSocket socket;
    for (int attempt = 0; attempt < 40; ++attempt) {
        socket.connectToServer(key);
        if (socket.state() == QLocalSocket::ConnectedState || socket.waitForConnected(50)) {
            auto message = path.toUtf8();
            message.append('\n');
            if (socket.write(message) != message.size()) return false;
            socket.flush();
            if (!socket.canReadLine()) socket.waitForReadyRead(2000);
            return socket.readLine() == "OK\n";
        }
        socket.abort();
        Sleep(50);
    }
    return false;
}

}

int main(int argc, char* argv[])
{
    const bool smoke = std::any_of(argv + 1, argv + argc, [](const char* value) {
        return std::string_view(value) == "--smoke-test";
    });
    const titania::AppIdentity identity{
        QStringLiteral("Strophe"),
        QStringLiteral("IanRastall.MkaDesktop"),
        mkaplayer::MainViewModel::applicationVersion(),
        QStringLiteral("MIT"),
    };
    titania::prepareProcess(identity);
    QApplication app(argc, argv);
    if (!smoke) keepSettings();
    titania::initialize(app, identity);
    app.setWindowIcon(QIcon(QStringLiteral(":/app.ico")));

    QCommandLineParser arguments;
    arguments.addHelpOption();
    arguments.addVersionOption();
    arguments.addPositionalArgument(QStringLiteral("album"), QObject::tr("Audio file to open."));
    const auto hiddenSwitch = [&](const QString& name, const QString& value = {}) {
        QCommandLineOption option(name);
        option.setFlags(QCommandLineOption::HiddenFromHelp);
        option.setValueName(value);
        arguments.addOption(option);
        return option;
    };
    hiddenSwitch(QStringLiteral("smoke-test"));
    const auto data = hiddenSwitch(QStringLiteral("data"), QStringLiteral("folder"));
    const auto output = hiddenSwitch(QStringLiteral("ao"), QStringLiteral("driver"));
    const auto seek = hiddenSwitch(QStringLiteral("seek"), QStringLiteral("seconds"));
    // For measuring the picture against the sound: more arguments for the canvas program.
    const auto canvas = hiddenSwitch(QStringLiteral("canvas"), QStringLiteral("arguments"));
    const auto play = hiddenSwitch(QStringLiteral("play"));
    arguments.process(app);

    const auto files = arguments.positionalArguments();
    if (files.size() > 1) arguments.showHelp(2);
    std::unique_ptr<QTemporaryDir> sandbox;
    mkaplayer::LaunchOptions options;
    options.persistent = !smoke && !arguments.isSet(data);
    if (smoke) {
        sandbox = std::make_unique<QTemporaryDir>(QDir::tempPath() + QStringLiteral("/mka-smoke-XXXXXX"));
        if (!sandbox->isValid()) return 1;
        options.data = sandbox->path();
        options.audioOutput = QStringLiteral("null");
    } else {
        options.data = arguments.isSet(data) ? QFileInfo(arguments.value(data)).absoluteFilePath()
            : QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/Titania/") + formerName;
        options.audioOutput = arguments.value(output);
    }
    if (options.data.isEmpty()) return 1;
    if (!files.isEmpty()) options.path = QFileInfo(files.front()).absoluteFilePath();
    options.play = arguments.isSet(play);
    options.canvasArguments = arguments.value(canvas).split(QLatin1Char(' '), Qt::SkipEmptyParts);
    if (arguments.isSet(seek)) {
        bool valid = false;
        const auto position = arguments.value(seek).toDouble(&valid);
        if (!valid || !std::isfinite(position) || position < 0) return 2;
        options.seek = position;
    }

    const auto key = QStringLiteral("MkaDesktop-") + QString::fromLatin1(
        QCryptographicHash::hash(QDir::cleanPath(options.data).toCaseFolded().toUtf8(), QCryptographicHash::Sha256).toHex());
    const SessionLock lock(key);
    if (!smoke && !lock.primary()) return forwardLaunch(key, options.path) ? 0 : 1;

    mkaplayer::MainViewModel model;
    mkaplayer::ui::MainWindow window(model, options.persistent);
    window.setAttribute(Qt::WA_DontShowOnScreen, smoke);
    window.show();

    QLocalServer server;
    if (!smoke) {
        server.setSocketOptions(QLocalServer::UserAccessOption);
        if (!server.listen(key)) return 1;
        QObject::connect(&server, &QLocalServer::newConnection, &window, [&] {
            while (auto* socket = server.nextPendingConnection()) {
                socket->setReadBufferSize(128 * 1024);
                const auto consume = [&window, socket] {
                    if (socket->canReadLine()) {
                        auto request = socket->readLine();
                        request.chop(1);
                        window.receiveLaunch(QString::fromUtf8(request));
                        socket->write("OK\n");
                        socket->flush();
                    }
                };
                QObject::connect(socket, &QLocalSocket::readyRead, &window, consume);
                QObject::connect(socket, &QLocalSocket::disconnected, socket, &QObject::deleteLater);
                consume();
            }
        });
    }

    int smokeResult = 1;
    if (smoke) {
        QObject::connect(&model, &mkaplayer::MainViewModel::feedbackChanged, &window, [&] {
            if (model.ready() || !model.notice().isEmpty()) {
                smokeResult = window.smokeTest() ? 0 : 1;
                window.close();
            }
        });
        QTimer::singleShot(15000, &app, [&] { app.exit(1); });
    }
    QTimer::singleShot(0, &model, [&] { model.start(std::move(options)); });
    const int result = app.exec();
    return smoke ? (result != 0 ? result : smokeResult) : result;
}

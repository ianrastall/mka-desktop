#include "settings_upgrade.hpp"

#include <catch2/catch_test_macros.hpp>
#include <QTemporaryDir>

TEST_CASE("Settings upgrade takes the most recent profile once and skips setup keys")
{
    QTemporaryDir dir;
    REQUIRE(dir.isValid());
    QSettings current(dir.filePath("current.ini"), QSettings::IniFormat);
    QSettings strophe(dir.filePath("strophe.ini"), QSettings::IniFormat);
    QSettings desktop(dir.filePath("desktop.ini"), QSettings::IniFormat);
    current.setValue("Capabilities/ApplicationName", "Sophia");
    strophe.setValue("Capabilities/ApplicationName", "Strophe");
    desktop.setValue("player/volume", 25);

    SECTION("Direct upgrade from MKA Desktop")
    {
        sophia::upgradeSettings(current, strophe, desktop);
        CHECK(current.value("player/volume").toInt() == 25);
    }
    SECTION("Strophe takes precedence")
    {
        strophe.setValue("player/volume", 50);
        sophia::upgradeSettings(current, strophe, desktop);
        CHECK(current.value("player/volume").toInt() == 50);
    }
    current.setValue("player/volume", 75);
    sophia::upgradeSettings(current, strophe, desktop);
    CHECK(current.value("player/volume").toInt() == 75);
    CHECK(current.value("Capabilities/ApplicationName").toString() == QStringLiteral("Sophia"));
    CHECK(desktop.value("player/volume").toInt() == 25);
}

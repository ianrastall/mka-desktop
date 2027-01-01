#pragma once

#include <QSettings>

namespace sophia {

// The installer creates Capabilities before first launch. It is never user state.
inline void upgradeSettings(QSettings& current, QSettings& strophe, QSettings& desktop)
{
    const auto userKeys = [](QSettings& settings) {
        settings.setFallbacksEnabled(false);
        auto keys = settings.allKeys();
        keys.removeIf([](const QString& key) { return key.startsWith(QStringLiteral("Capabilities/")); });
        return keys;
    };
    if (!userKeys(current).isEmpty()) return;
    for (auto* source : {&strophe, &desktop}) {
        const auto keys = userKeys(*source);
        if (keys.isEmpty()) continue;
        for (const auto& key : keys) current.setValue(key, source->value(key));
        break;
    }
}

}

// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QPalette>
#include <QProcess>
#include <QStandardPaths>
#include <QString>
#include <QStringList>

namespace novae {
// Desktop detection is deliberately based on freedesktop environment variables;
// no desktop-specific library or D-Bus service is required.
inline QString currentDesktop() {
    QString value = qEnvironmentVariable("XDG_CURRENT_DESKTOP");
    if (value.isEmpty()) value = qEnvironmentVariable("XDG_SESSION_DESKTOP");
    if (value.isEmpty()) value = qEnvironmentVariable("DESKTOP_SESSION");
    return value.trimmed().toLower();
}

inline QString desktopKind() {
    const QString desktop = currentDesktop();
    if (desktop.contains("gnome")) return "gnome";
    if (desktop.contains("cosmic")) return "cosmic";
    if (desktop.contains("xfce")) return "xfce";
    if (desktop.contains("openbox")) return "openbox";
    if (desktop.contains("sway")) return "sway";
    if (desktop.contains("kde") || desktop.contains("plasma")) return "plasma";
    return "unknown";
}

inline bool darkPalette(const QPalette &palette) {
    const QString override = qEnvironmentVariable("NOVAE_COLOR_SCHEME").trimmed().toLower();
    if (override == "dark" || override == "novaedark") return true;
    if (override == "light" || override == "novaelight") return false;
    return palette.color(QPalette::Window).lightness() < 128;
}

inline bool launchFirstAvailable(const QStringList &candidates) {
    for (const QString &candidate : candidates) {
        const QString executable = QStandardPaths::findExecutable(candidate);
        if (!executable.isEmpty() && QProcess::startDetached(executable)) return true;
    }
    return false;
}
} // namespace novae

// SPDX-License-Identifier: GPL-3.0-or-later
#include "welcome.hpp"
#include "desktop.hpp"
#include <QApplication>
#include <QFile>
#include <iostream>

int main(int argc, char **argv) {
    QApplication app(argc, argv);
    int failures = 0;
    auto check = [&](bool ok, const char *what) {
        if (!ok) { std::cerr << "FAIL: " << what << '\n'; ++failures; }
    };
    novae::Welcome window;
    check(window.pageCount() == 4, "four navigation pages");
    check(window.pageTitle(0) == "Overview", "overview page title");
    check(window.pageTitle(1) == "System", "system page title");
    check(window.pageTitle(2) == "Updates", "updates page title");
    check(window.pageTitle(3) == "Help & community", "help page title");
    check(window.smokeReady(), "welcome page has loaded");
    check(QFile::exists("novae-welcome.svg"), "application icon exists");
    const auto setDesktop = [](const char *name, const char *value) { qputenv(name, value); };
    qunsetenv("XDG_SESSION_DESKTOP"); qunsetenv("DESKTOP_SESSION");
    setDesktop("XDG_CURRENT_DESKTOP", "KDE"); check(novae::desktopKind() == "plasma", "KDE desktop detection");
    setDesktop("XDG_CURRENT_DESKTOP", "GNOME"); check(novae::desktopKind() == "gnome", "GNOME desktop detection");
    setDesktop("XDG_CURRENT_DESKTOP", "COSMIC"); check(novae::desktopKind() == "cosmic", "COSMIC desktop detection");
    setDesktop("XDG_CURRENT_DESKTOP", "XFCE"); check(novae::desktopKind() == "xfce", "Xfce desktop detection");
    setDesktop("XDG_CURRENT_DESKTOP", "openbox"); check(novae::desktopKind() == "openbox", "Openbox desktop detection");
    setDesktop("XDG_CURRENT_DESKTOP", "sway"); check(novae::desktopKind() == "sway", "Sway desktop detection");
    qunsetenv("XDG_CURRENT_DESKTOP"); setDesktop("XDG_SESSION_DESKTOP", "plasma");
    check(novae::desktopKind() == "plasma", "session desktop fallback");
    setDesktop("NOVAE_COLOR_SCHEME", "dark");
    check(novae::darkPalette(QApplication::palette()), "explicit Novae dark override");
    setDesktop("NOVAE_COLOR_SCHEME", "light");
    check(!novae::darkPalette(QApplication::palette()), "explicit Novae light override");
    qunsetenv("NOVAE_COLOR_SCHEME");
    return failures ? 1 : 0;
}

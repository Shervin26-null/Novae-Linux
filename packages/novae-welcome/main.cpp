// SPDX-License-Identifier: GPL-3.0-or-later
#include "welcome.hpp"
#include <QApplication>
#include <QPalette>
#include <QTimer>
#include <QSettings>
#include <iostream>

int main(int argc, char **argv) {
    using namespace novae;
    if (argc == 2 && QString::fromLocal8Bit(argv[1]) == "--version") {
        std::cout << "Novae Welcome " << NOVAE_VERSION << '\n';
        return 0;
    }
    const QString mode = argc == 2 ? QString::fromLocal8Bit(argv[1]) : QString{};
    const bool smoke = mode == "--smoke-test";
    const bool firstRun = mode == "--first-run";
    QApplication app(argc, argv);
    app.setApplicationName("Novae Welcome");
    app.setApplicationVersion(NOVAE_VERSION);
    app.setDesktopFileName("novae-welcome");
    QSettings settings("Novae", "Welcome");
    if (firstRun && settings.value("onboarding/completed", false).toBool()) return 0;
    if (firstRun) settings.setValue("onboarding/completed", true);
    const bool dark = app.palette().color(QPalette::Window).lightness() < 128;
    auto palette = app.palette();
    palette.setColor(QPalette::Window, QColor(dark ? "#11111a" : "#f7f7fc"));
    palette.setColor(QPalette::WindowText, QColor(dark ? "#f5f3fc" : "#201a35"));
    palette.setColor(QPalette::Base, QColor(dark ? "#1c1c2a" : "#ffffff"));
    palette.setColor(QPalette::Text, palette.color(QPalette::WindowText));
    palette.setColor(QPalette::Highlight, QColor("#7142d5"));
    palette.setColor(QPalette::HighlightedText, Qt::white);
    app.setPalette(palette);
    Welcome window;
    window.show();
    if (smoke) {
        QTimer::singleShot(1500, &app, [&] { app.exit(window.smokeReady() ? 0 : 1); });
        QTimer::singleShot(10000, &app, [&] { app.exit(1); });
    }
    return app.exec();
}

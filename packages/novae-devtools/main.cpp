// SPDX-License-Identifier: GPL-3.0-or-later
#include "store.hpp"
#include <QApplication>
#include <QPalette>
#include <QTimer>
#include <iostream>

int main(int argc, char **argv) {
    using namespace novae;
    if (argc == 2 && string_view(argv[1]) == "--list-packages") {
        for (auto &tool : catalog) std::cout << tool.id << '\n';
        return 0;
    }
    if (argc == 2 && string_view(argv[1]) == "--version") {
        std::cout << "Novae DevTools " << NOVAE_VERSION << '\n';
        return 0;
    }
    const bool smoke = argc == 2 && string_view(argv[1]) == "--smoke-test";
    QApplication app(argc, argv);
    app.setApplicationName("Novae DevTools");
    app.setApplicationVersion(NOVAE_VERSION);
    app.setDesktopFileName("novae-devtools");
    styleApplication(app.palette().color(QPalette::Window).lightness() < 128);
    Store store;
    store.show();
    store.refresh();
    if (smoke) {
        QTimer poll;
        QObject::connect(&poll, &QTimer::timeout, &store, [&] {
            if (store.ready()) app.exit(store.count() == int(std::size(catalog)) &&
                !store.grab().isNull() ? 0 : 1);
        });
        poll.start(50);
        QTimer::singleShot(30000, &app, [&]{ app.exit(1); });
        return app.exec();
    }
    return app.exec();
}

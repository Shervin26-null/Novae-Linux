// SPDX-License-Identifier: GPL-3.0-or-later
#include "window.hpp"
#include "catalog.hpp"
#include <QApplication>
#include <QPalette>
#include <QTimer>
#include <iostream>

int main(int argc,char **argv) {
    using namespace novae;
    if (argc==2 && string_view(argv[1])=="--list-packages") {
        for (auto tool:catalog) std::cout << tool.id << '\n';
        return 0;
    }
    if (argc==2 && string_view(argv[1])=="--version") {
        std::cout << "Novae Drivers " NOVAE_VERSION "\n"; return 0;
    }
    if (argc==2 && string_view(argv[1])=="--report") {
        QCoreApplication app(argc,argv);
        const auto scan=scanHost();
        if (!scan.error.isEmpty()) {std::cerr<<scan.error.toStdString()<<'\n';return 1;}
        if (scan.noBus) std::cout<<"PCI and USB inventory unavailable\n";
        for (const auto &i:scan.items)
            std::cout<<std::array{"Mandatory","Optional","Not needed"}[i.group]<<" | "
                <<i.name.toStdString()<<" | "<<i.reason.toStdString()<<" | "<<i.packages.join(' ').toStdString()<<'\n';
        return 0;
    }
    QApplication app(argc,argv);
    app.setApplicationName("Novae Drivers");
    app.setApplicationVersion(NOVAE_VERSION);
    app.setDesktopFileName("novae-drivers");
    Window w(app.palette().color(QPalette::Window).lightness()<128,
             "/usr/share/icons/hicolor/scalable/apps/novae-drivers.svg");
    if (app.arguments().contains("--smoke-test")) {
        // Do not probe a build runner while it assembles a live image.
        w.showResults({});
        w.show(); app.processEvents();
        return w.grab().isNull() || w.windowIcon().isNull();
    }
    w.show();
    w.refresh();
    return app.exec();
}

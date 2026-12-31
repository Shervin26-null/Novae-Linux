// SPDX-License-Identifier: GPL-3.0-or-later
#include "welcome.hpp"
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
    return failures ? 1 : 0;
}

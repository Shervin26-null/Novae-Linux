// SPDX-License-Identifier: GPL-3.0-or-later
#include "desktop.hpp"
#include "store.hpp"
#include <QApplication>
#include <QFile>
#include <QLabel>
#include <QLineEdit>
#include <QProcess>
#include <QPushButton>
#include <QSvgRenderer>
#include <QTimer>
#include <iostream>

using namespace novae;
#define CHECK(test) do { if (!(test)) { std::cerr << "Failed at " << __LINE__ << ": " #test "\n"; std::exit(1); } } while (false)

static QPushButton *button(QWidget &widget, const QString &name, const QString &id = {}) {
    for (auto *b : widget.findChildren<QPushButton *>(name))
        if (id.isEmpty() || b->property("package").toString() == id || b->text().trimmed() == id)
            return b;
    std::cerr << "Missing button " << name.toStdString() << " " << id.toStdString() << '\n';
    std::exit(1);
}

int main(int argc, char **argv) {
    QApplication app(argc, argv);
    const auto setDesktop = [](const char *name, const char *value) { qputenv(name, value); };
    qunsetenv("XDG_SESSION_DESKTOP"); qunsetenv("DESKTOP_SESSION");
    setDesktop("XDG_CURRENT_DESKTOP", "KDE"); CHECK(desktopKind() == "plasma");
    setDesktop("XDG_CURRENT_DESKTOP", "GNOME"); CHECK(desktopKind() == "gnome");
    setDesktop("XDG_CURRENT_DESKTOP", "COSMIC"); CHECK(desktopKind() == "cosmic");
    setDesktop("XDG_CURRENT_DESKTOP", "XFCE"); CHECK(desktopKind() == "xfce");
    setDesktop("XDG_CURRENT_DESKTOP", "openbox"); CHECK(desktopKind() == "openbox");
    setDesktop("XDG_CURRENT_DESKTOP", "sway"); CHECK(desktopKind() == "sway");
    setDesktop("NOVAE_COLOR_SCHEME", "dark"); CHECK(darkPalette(app.palette()));
    setDesktop("NOVAE_COLOR_SCHEME", "light"); CHECK(!darkPalette(app.palette()));
    qunsetenv("NOVAE_COLOR_SCHEME"); qunsetenv("XDG_CURRENT_DESKTOP");

    QSet<QString> ids, sections;
    for (const auto &tool : catalog) {
        CHECK(findTool(tool.id) == &tool);
        CHECK(!ids.contains(str(tool.id)));
        CHECK(std::ranges::find(categories, tool.category) != std::end(categories));
        CHECK(!tool.description.empty() && !tool.label.empty() && !tool.mark.empty());
        ids.insert(str(tool.id)); sections.insert(str(tool.category));
    }
    CHECK(ids.size() >= 60 && sections.size() == std::ssize(categories));
    for (auto &kit : kits) {
        QSet<QString> seen;
        for (auto &id : kitIds(kit)) {
            CHECK(ids.contains(id) && !seen.contains(id));
            seen.insert(id);
        }
        CHECK(seen.size() > 1);
    }
    string_view allowed[]{"gcc", "zig"};
    CHECK((transaction(allowed) == Arguments{managerPath, "-Syu", "--needed", "--color", "never",
                                             "--noprogressbar", "--", "gcc", "zig"}));
    CHECK(transaction({}).empty());
    for (auto bad : {"-R", "--config", "--noconfirm", "gcc", "gcc;id", "foo/pkg", "unknown", "/tmp/file"}) {
        string_view refused[]{"gcc", bad};
        CHECK(transaction(refused).empty());
        CHECK(QProcess::execute("./install-helper", {"gcc", bad}) == 64);
    }
    CHECK(parsePrompt(":: Proceed with installation? [Y/n] ") == Prompt::Confirm);
    CHECK(parsePrompt(":: Replace package? [y/N] ") == Prompt::Confirm);
    CHECK(parsePrompt("Enter a number (default=1): ") == Prompt::Number);
    CHECK(parsePrompt(":: Proceed with installation? [Y/") == Prompt::None);
    CHECK(parsePrompt("installing ninja...") == Prompt::None);

    CHECK(QSvgRenderer(QStringLiteral("novae-devtools.svg")).isValid());
    styleApplication(!app.arguments().contains("--light"));
    Store w("novae-devtools.svg");
    w.show();
    const auto inventory = readInventory("python 3.13.1-1\nbash 5.3-1\n");
    CHECK(inventory.value("python") == "3.13.1-1");
    w.showInventory(inventory);
    app.processEvents();
    auto *search = w.findChild<QLineEdit *>("search");
    CHECK(search && w.count() == ids.size());
    CHECK(!button(w, "add", "python")->isEnabled());
    CHECK(!button(w, "primary")->isEnabled());
    search->setText("GiT deLTa");
    CHECK(button(w, "add", "git-delta")->isVisible() && w.count() >= 1);
    search->setText("does-not-exist");
    CHECK(w.count() == 0);
    search->clear();
    button(w, "nav", "Installed")->click();
    CHECK(w.count() == 1);
    button(w, "nav", "Compilers")->click();
    CHECK(w.count() > 2 && w.count() < ids.size());
    button(w, "nav", "Explore")->click();
    button(w, "kit", "+  C / C++")->click();
    button(w, "kit", "+  LLVM")->click();
    CHECK(w.selectedCount() == 9);
    button(w, "kit", "+  Python")->click();
    CHECK(w.selectedCount() == 13);
    button(w, "add", "gcc")->click();
    CHECK(w.selectedCount() == 12);
    button(w, "nav", "Selected  (12)")->click();
    CHECK(w.count() == 12);
    QTimer::singleShot(0, [&] {
        auto *dialog = QApplication::activeModalWidget();
        CHECK(dynamic_cast<Review *>(dialog));
        button(*dialog, "closeReview")->click();
    });
    button(w, "primary")->click();
    CHECK(w.ready() && w.selectedCount() == 12);
    w.showInventory({}, "Unavailable");
    CHECK(!w.ready() && !button(w, "primary")->isEnabled());
    w.showInventory(readInventory("llvm 21.0-1\nninja 1.0-1\n"));
    CHECK(w.selectedCount() == 10);
    button(w, "clear")->click();
    CHECK(!w.selectedCount() && w.count() == 0);
    button(w, "nav", "Explore")->click();
    for (auto width : {820, 980, 1000, 1300, 1550, 1160}) {
        w.resize(width, 792);
        app.processEvents();
        CHECK(!w.grab().isNull());
        CHECK(w.width() == width);
        for (auto *b : w.findChildren<QPushButton *>("add")) {
            if (b->isVisible()) CHECK(b->width() >= b->fontMetrics().horizontalAdvance(b->text()) + 26);
        }
    }
    if (app.arguments().contains("--snapshot") && argc >= 4) {
        QFile input(argv[2]);
        CHECK(input.open(QIODevice::ReadOnly));
        w.showInventory(readInventory(input.readAll()));
        button(w, "kit", "+  C / C++")->click();
        search->clearFocus();
        app.processEvents();
        CHECK(w.grab().save(argv[3]));
    }
    std::cout << "PASS  " << ids.size() << " package IDs, " << std::size(kits)
              << " kits, helper restrictions, prompts, search, filters, cart, review, refresh and resizing\n";
}

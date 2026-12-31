// SPDX-License-Identifier: GPL-3.0-or-later
#include "welcome.hpp"
#include "desktop.hpp"
#include <QApplication>
#include <QDesktopServices>
#include <QFile>
#include <QFrame>
#include <QGridLayout>
#include <QPair>
#include <QHBoxLayout>
#include <QLabel>
#include <QIcon>
#include <QWidget>
#include <QProcess>
#include <QPushButton>
#include <QScrollArea>
#include <QStackedWidget>
#include <QSysInfo>
#include <QVBoxLayout>
#include <QUrl>
#include <QFont>
#include <QRegularExpression>
#include <QDateTime>
#include <QFileInfo>
#include <QDir>

namespace novae {
namespace {
QString readValue(const QString &path, const QString &key) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) return {};
    const auto lines = QString::fromUtf8(file.readAll()).split('\n');
    for (const auto &line : lines) {
        if (line.startsWith(key + "=")) {
            QString value = line.section('=', 1).trimmed();
            if (value.startsWith('"') && value.endsWith('"')) value = value.mid(1, value.size() - 2);
            return value;
        }
    }
    return {};
}
QLabel *label(const QString &text, const QString &name = {}) {
    auto *w = new QLabel(text);
    if (!name.isEmpty()) w->setObjectName(name);
    w->setWordWrap(true);
    return w;
}
QString accent(bool dark) { return dark ? "#c4a4ff" : "#6131bc"; }
}

SystemFacts SystemFacts::read() {
    SystemFacts f;
    f.version = readValue("/etc/os-release", "PRETTY_NAME");
    if (f.version.isEmpty()) f.version = "Linux";
    f.hostname = QSysInfo::machineHostName();
    f.kernel = QSysInfo::kernelVersion();
    f.desktop = qEnvironmentVariable("XDG_CURRENT_DESKTOP", "Novae Desktop");
    f.architecture = QSysInfo::currentCpuArchitecture();
    return f;
}

Welcome::Welcome(QWidget *parent) : QMainWindow(parent) {
    setObjectName("welcome");
    setWindowTitle("Novae Welcome");
    setMinimumSize(820, 600);
    resize(1120, 760);
    setWindowIcon(QIcon::fromTheme("novae-welcome"));
    auto *root = new QHBoxLayout;
    root->setContentsMargins(0, 0, 0, 0);
    root->setSpacing(0);
    auto *central = new QWidget;
    central->setObjectName("centralWidget");
    central->setLayout(root);
    setCentralWidget(central);

    auto *rail = new QFrame;
    rail->setObjectName("rail");
    rail->setFixedWidth(220);
    auto *nav = new QVBoxLayout(rail);
    nav->setContentsMargins(18, 26, 18, 20);
    nav->setSpacing(6);
    auto *brand = new QHBoxLayout;
    auto *mark = label("N", "mark");
    mark->setAlignment(Qt::AlignCenter);
    mark->setFixedSize(42, 42);
    brand->addWidget(mark);
    auto *brandText = new QVBoxLayout;
    brandText->setSpacing(0);
    brandText->addWidget(label("NOVAE", "wordmark"));
    brandText->addWidget(label("Welcome", "brand"));
    brand->addLayout(brandText);
    nav->addLayout(brand);
    nav->addSpacing(28);
    nav->addWidget(label("YOUR DESKTOP", "legend"));
    const QStringList names{"Overview", "System", "Updates", "Help & community"};
    for (int i = 0; i < names.size(); ++i) {
        auto *button = new QPushButton(names[i]);
        button->setObjectName("nav");
        button->setCheckable(true);
        button->setCursor(Qt::PointingHandCursor);
        navigation.push_back(button);
        nav->addWidget(button);
        connect(button, &QPushButton::clicked, this, [this, i] { navigate(i); });
    }
    nav->addStretch();
    nav->addWidget(label("Dream · Build · Explore", "tagline"));
    root->addWidget(rail);

    auto *body = new QWidget;
    auto *column = new QVBoxLayout(body);
    column->setContentsMargins(30, 24, 30, 20);
    column->setSpacing(14);
    auto *top = new QHBoxLayout;
    auto *topText = new QVBoxLayout;
    topText->setSpacing(2);
    topText->addWidget(label("GETTING STARTED", "kicker"));
    topText->addWidget(label("Make this desktop yours.", "topTitle"));
    top->addLayout(topText, 1);
    auto *settings = new QPushButton("Desktop Settings ↗");
    settings->setObjectName("quiet");
    connect(settings, &QPushButton::clicked, this, [this] { launch("novae-settings"); });
    top->addWidget(settings, 0, Qt::AlignTop);
    column->addLayout(top);
    pages = new QStackedWidget;
    pages->addWidget(makeHome());
    pages->addWidget(makeSystem());
    pages->addWidget(makeUpdates());
    pages->addWidget(makeHelp());
    column->addWidget(pages, 1);
    auto *footer = new QHBoxLayout;
    status = label("Ready when you are.", "status");
    footer->addWidget(status, 1);
    footer->addWidget(label(QString("Novae Linux · %1").arg(NOVAE_VERSION), "version"));
    column->addLayout(footer);
    root->addWidget(body, 1);

    const bool dark = palette().color(QPalette::Window).lightness() < 128;
    const QString bg = dark ? "#11111a" : "#f7f7fc";
    const QString railColor = dark ? "#171721" : "#f0eff7";
    const QString ink = dark ? "#f5f3fc" : "#201a35";
    const QString muted = dark ? "#b0aec6" : "#5c576d";
    const QString edge = dark ? "#333241" : "#dcd9e9";
    const QString surface = dark ? "#1e1e2b" : "#ffffff";
    const QString tint = dark ? "#33264f" : "#eee6fe";
    const QString purple = accent(dark);
    setStyleSheet(QString(R"(
        QWidget#centralWidget { background: %1; }
        QMainWindow, QWidget#centralWidget { background: %1; color: %2; }
        QFrame#rail { background: %3; border-right: 1px solid %4; }
        QLabel { background: transparent; color: %2; font-size: 13px; }
        QLabel#mark { color: white; background: #7242d6; border-radius: 13px; font-size: 25px; font-weight: 800; }
        QLabel#wordmark, QLabel#kicker, QLabel#legend { color: %5; font-size: 10px; font-weight: 800; letter-spacing: 1.8px; }
        QLabel#brand { font-size: 18px; font-weight: 750; }
        QLabel#legend { color: %6; padding: 5px 8px; }
        QLabel#tagline, QLabel#version { color: %6; font-size: 11px; }
        QLabel#topTitle { font-size: 25px; font-weight: 760; }
        QLabel#heroTitle { font-size: 32px; font-weight: 800; }
        QLabel#heroBody, QLabel#muted, QLabel#desc { color: %6; }
        QLabel#sectionTitle { font-size: 20px; font-weight: 750; }
        QLabel#cardTitle { font-size: 16px; font-weight: 700; }
        QLabel#eyebrow { color: %5; font-size: 10px; font-weight: 800; letter-spacing: 1.4px; }
        QLabel#status { color: %6; font-size: 11px; }
        QFrame#hero { background: %7; border: 1px solid %4; border-radius: 18px; }
        QFrame#card { background: %8; border: 1px solid %4; border-radius: 14px; }
        QPushButton { color: %2; background: %8; border: 1px solid %4; border-radius: 9px; padding: 9px 14px; font-weight: 650; }
        QPushButton:hover { background: %9; border-color: %5; }
        QPushButton#primary { color: white; background: #7242d6; border-color: #9266ec; padding: 10px 17px; }
        QPushButton#primary:hover { background: #8654ea; }
        QPushButton#quiet { background: transparent; }
        QPushButton#nav { background: transparent; border: 1px solid transparent; text-align: left; padding: 10px 12px; color: %6; }
        QPushButton#nav:hover { color: %2; background: %8; }
        QPushButton#nav:checked { color: %5; background: %9; font-weight: 750; }
        QPushButton:focus { border-color: %5; }
        QScrollArea { border: 0; background: transparent; }
        QScrollBar:vertical { width: 7px; background: transparent; }
        QScrollBar::handle:vertical { background: %4; min-height: 34px; border-radius: 3px; }
    )").arg(bg, ink, railColor, edge, purple, muted, tint, surface, tint));
    navigate(0);
}

QWidget *Welcome::makeCard(const QString &eyebrow, const QString &title,
                           const QString &body, const QString &action,
                           const QString &target, bool primary) {
    auto *frame = new QFrame;
    frame->setObjectName("card");
    auto *layout = new QVBoxLayout(frame);
    layout->setContentsMargins(18, 16, 18, 16);
    layout->setSpacing(9);
    layout->addWidget(label(eyebrow.toUpper(), "eyebrow"));
    layout->addWidget(label(title, "cardTitle"));
    auto *description = label(body, "desc");
    description->setMinimumHeight(44);
    layout->addWidget(description, 1);
    auto *button = new QPushButton(action);
    if (primary) button->setObjectName("primary");
    connect(button, &QPushButton::clicked, this, [this, target] { launch(target); });
    layout->addWidget(button, 0, Qt::AlignLeft);
    return frame;
}

QWidget *Welcome::makeHome() {
    auto *page = new QWidget;
    auto *layout = new QVBoxLayout(page);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(16);
    auto *hero = new QFrame;
    hero->setObjectName("hero");
    auto *heroLayout = new QHBoxLayout(hero);
    heroLayout->setContentsMargins(28, 26, 24, 24);
    auto *copy = new QVBoxLayout;
    copy->setSpacing(10);
    copy->addWidget(label("WELCOME TO NOVAE", "kicker"));
    copy->addWidget(label("A fresh space\nfor what’s next.", "heroTitle"));
    auto *desc = label("Your desktop is ready. Set up the essentials, explore the tools, and shape a workspace that feels like yours.", "heroBody");
    desc->setMaximumWidth(520);
    copy->addWidget(desc);
    auto *start = new QPushButton("Explore your system");
    start->setObjectName("primary");
    connect(start, &QPushButton::clicked, this, [this] { navigate(1); });
    copy->addWidget(start, 0, Qt::AlignLeft);
    heroLayout->addLayout(copy, 1);
    auto *symbol = label("✦", "heroSymbol");
    symbol->setAlignment(Qt::AlignCenter);
    symbol->setStyleSheet("color:#9a78e8;font-size:108px;font-weight:300;");
    symbol->setMinimumWidth(180);
    heroLayout->addWidget(symbol);
    layout->addWidget(hero);
    layout->addWidget(label("A GOOD PLACE TO BEGIN", "kicker"));
    auto *grid = new QGridLayout;
    grid->setSpacing(12);
    grid->addWidget(makeCard("Personalize", "Make it yours", "Choose Novae dark or light appearance, wallpaper, displays and desktop preferences.", "Open settings", "novae-settings"), 0, 0);
    grid->addWidget(makeCard("Software", "Find your next app", "Open the software center available in your desktop session, or use pacman for package management.", "Open software center", "novae-software"), 0, 1);
    grid->addWidget(makeCard("Build", "Tools for makers", "Explore compilers, editors, SDKs and curated development kits.", "Explore DevTools", "novae-devtools"), 1, 0);
    grid->addWidget(makeCard("Stay current", "Keep things up to date", "Check for available system updates and review what is ready to install.", "Check updates", "page:2"), 1, 1);
    layout->addLayout(grid);
    layout->addStretch();
    return page;
}

QWidget *Welcome::makeSystem() {
    auto *page = new QWidget;
    auto *layout = new QVBoxLayout(page);
    layout->setContentsMargins(0, 4, 0, 0);
    layout->setSpacing(14);
    layout->addWidget(label("Your system at a glance", "sectionTitle"));
    layout->addWidget(label("A quick overview of this installation and shortcuts to the settings that matter.", "muted"));
    const auto f = SystemFacts::read();
    auto *facts = new QFrame;
    facts->setObjectName("card");
    auto *grid = new QGridLayout(facts);
    grid->setContentsMargins(20, 18, 20, 18);
    grid->setHorizontalSpacing(30);
    grid->setVerticalSpacing(18);
    const QVector<QPair<QString, QString>> values{{"DISTRIBUTION", f.version}, {"HOSTNAME", f.hostname}, {"KERNEL", f.kernel}, {"DESKTOP", f.desktop}, {"ARCHITECTURE", f.architecture}};
    for (qsizetype i = 0; i < values.size(); ++i) {
        auto *cell = new QVBoxLayout;
        cell->addWidget(label(values[i].first, "eyebrow"));
        cell->addWidget(label(values[i].second, "cardTitle"));
        grid->addLayout(cell, int(i / 2), int(i % 2));
    }
    layout->addWidget(facts);
    layout->addWidget(label("QUICK SETTINGS", "kicker"));
    auto *shortcuts = new QGridLayout;
    shortcuts->setSpacing(10);
    shortcuts->addWidget(makeCard("Appearance", "Colors & style", "Switch Novae dark and light appearance and configure the desktop wallpaper.", "Open settings", "novae-settings"), 0, 0);
    shortcuts->addWidget(makeCard("Connectivity", "Network & Bluetooth", "Manage wireless networks, wired connections and nearby devices.", "Network settings", "novae-settings"), 0, 1);
    shortcuts->addWidget(makeCard("Devices", "Displays & sound", "Open the display and input settings available in this desktop session.", "Display settings", "novae-settings"), 1, 0);
    shortcuts->addWidget(makeCard("Accounts", "Users & privacy", "Review account and privacy controls provided by your desktop environment.", "User settings", "novae-settings"), 1, 1);
    layout->addLayout(shortcuts);
    layout->addStretch();
    return page;
}

QWidget *Welcome::makeUpdates() {
    auto *page = new QWidget;
    auto *layout = new QVBoxLayout(page);
    layout->setContentsMargins(0, 4, 0, 0);
    layout->setSpacing(14);
    layout->addWidget(label("Updates keep your system healthy", "sectionTitle"));
    layout->addWidget(label("See which package upgrades are available from the repository metadata currently cached by pacman. Review changes in your package manager before applying them.", "muted"));
    auto *card = new QFrame;
    card->setObjectName("card");
    auto *inner = new QVBoxLayout(card);
    inner->setContentsMargins(22, 20, 22, 20);
    inner->setSpacing(12);
    inner->addWidget(label("SYSTEM UPDATE CHECK", "eyebrow"));
    updateSummary = label("No update check has been run in this session.", "cardTitle");
    inner->addWidget(updateSummary);
    auto *buttons = new QHBoxLayout;
    auto *check = new QPushButton("List available updates");
    check->setObjectName("primary");
    connect(check, &QPushButton::clicked, this, &Welcome::refreshUpdates);
    auto *discover = new QPushButton("Open software center");
    connect(discover, &QPushButton::clicked, this, [this] { launch("novae-software"); });
    buttons->addWidget(check, 0, Qt::AlignLeft);
    buttons->addWidget(discover, 0, Qt::AlignLeft);
    buttons->addStretch();
    inner->addLayout(buttons);
    layout->addWidget(card);
    layout->addWidget(label("The check reads the local repository database with pacman -Qu. It does not refresh repository data or install, remove or change packages.", "muted"));
    layout->addStretch();
    return page;
}

QWidget *Welcome::makeHelp() {
    auto *page = new QWidget;
    auto *layout = new QVBoxLayout(page);
    layout->setContentsMargins(0, 4, 0, 0);
    layout->setSpacing(14);
    layout->addWidget(label("You’re not building alone.", "sectionTitle"));
    layout->addWidget(label("Find documentation, share feedback, and connect with the people who make Novae better.", "muted"));
    auto *grid = new QGridLayout;
    grid->setSpacing(12);
    grid->addWidget(makeCard("Documentation", "Learn your way around", "Guides and project information for getting started with Novae Linux.", "Open documentation", "https://github.com/Shervin26-null/Novae-Linux#readme", true), 0, 0);
    grid->addWidget(makeCard("Community", "Meet the community", "Ask questions, exchange ideas and share what you build.", "Visit discussions", "https://github.com/Shervin26-null/Novae-Linux/discussions"), 0, 1);
    grid->addWidget(makeCard("Contribute", "Help shape Novae", "Report a problem or contribute improvements to the project.", "View the project", "https://github.com/Shervin26-null/Novae-Linux"), 1, 0);
    grid->addWidget(makeCard("Feedback", "Tell us what you think", "Good ideas and clear bug reports help make the experience better.", "Report an issue", "https://github.com/Shervin26-null/Novae-Linux/issues"), 1, 1);
    layout->addLayout(grid);
    layout->addStretch();
    return page;
}

void Welcome::navigate(int index) {
    if (index < 0 || index >= pages->count()) return;
    pages->setCurrentIndex(index);
    for (int i = 0; i < navigation.size(); ++i) navigation[i]->setChecked(i == index);
    const QStringList headings{"A fresh space for what’s next", "Your Novae system", "System updates", "Help & community"};
    setWindowTitle(QString("Novae Welcome — %1").arg(headings[index]));
    if (index == 2 && !updateFinished) updateStatus("Ready to check the configured repositories.");
}

void Welcome::launch(const QString &target) {
    if (target == "novae-settings") {
        const QString desktop = desktopKind();
        QStringList candidates;
        if (desktop == "gnome") candidates = {"gnome-control-center"};
        else if (desktop == "cosmic") candidates = {"cosmic-settings"};
        else if (desktop == "xfce") candidates = {"xfce4-settings-manager"};
        else if (desktop == "openbox") candidates = {"obconf", "lxappearance"};
        else if (desktop == "sway") {
            const QString config = QDir::homePath() + "/.config/sway/config";
            const QStringList terminals{"foot", "kitty", "alacritty"};
            const QStringList editors{"nvim", "vim", "nano", "vi"};
            for (const auto &terminal : terminals) {
                const QString executable = QStandardPaths::findExecutable(terminal);
                if (executable.isEmpty()) continue;
                for (const auto &editor : editors) {
                    const QString editorPath = QStandardPaths::findExecutable(editor);
                    if (!editorPath.isEmpty() && QProcess::startDetached(executable, {"-e", editorPath, config})) return;
                }
            }
            candidates = {"nwg-look", "lxappearance"};
        }
        else if (desktop == "plasma") candidates = {"systemsettings"};
        else candidates = {"gnome-control-center", "cosmic-settings", "xfce4-settings-manager",
                           "systemsettings", "obconf", "nwg-look", "lxappearance"};
        if (!launchFirstAvailable(candidates))
            updateStatus("No desktop settings tool is installed. Install the settings application for this session.");
        return;
    }
    if (target == "novae-software") {
        const QString desktop = desktopKind();
        QStringList candidates;
        if (desktop == "cosmic") candidates = {"cosmic-store", "gnome-software", "plasma-discover"};
        else if (desktop == "gnome") candidates = {"gnome-software", "cosmic-store", "plasma-discover"};
        else if (desktop == "plasma") candidates = {"plasma-discover", "gnome-software", "cosmic-store"};
        else candidates = {"pamac-manager", "gnome-software", "cosmic-store", "plasma-discover"};
        if (launchFirstAvailable(candidates)) return;
        const QString terminal = QStandardPaths::findExecutable("kitty");
        if (!terminal.isEmpty() && QProcess::startDetached(terminal, {"--", "sh", "-lc",
                "printf 'Install packages with: sudo pacman -S <package>\\n\\n'; exec bash"})) return;
        updateStatus("No graphical software center is installed. Use pacman from a terminal to install packages.");
        return;
    }
    if (target.startsWith("page:")) {
        bool ok = false;
        const int index = target.mid(5).toInt(&ok);
        if (ok) navigate(index);
        return;
    }
    if (target.startsWith("https://") || target.startsWith("http://")) {
        QDesktopServices::openUrl(QUrl(target));
        return;
    }
    const QStringList parts = target.split(' ', Qt::SkipEmptyParts);
    if (parts.isEmpty()) return;
    if (!QProcess::startDetached(parts.first(), parts.mid(1)))
        updateStatus(QString("Could not start %1. Check that it is installed.").arg(parts.first()));
}

void Welcome::refreshUpdates() {
    updateFinished = false;
    updateSummary->setText("Checking repository metadata…");
    auto *process = new QProcess(this);
    process->setProgram("/usr/bin/pacman");
    process->setArguments({"-Qu"});
    connect(process, &QProcess::finished, this, [this, process](int code, QProcess::ExitStatus exit) {
        updateFinished = true;
        updateOutput = QString::fromLocal8Bit(process->readAllStandardOutput()).trimmed();
        const QString errors = QString::fromLocal8Bit(process->readAllStandardError()).trimmed();
        if (exit != QProcess::NormalExit || code != 0) {
            updateSummary->setText(errors.isEmpty() ? "The update check could not be completed." : errors);
            updateStatus("Update check failed.");
        } else if (updateOutput.isEmpty()) {
            updateSummary->setText("Your installed packages are up to date.");
            updateStatus("No pending package upgrades found.", true);
        } else {
            const int count = updateOutput.split('\n', Qt::SkipEmptyParts).size();
            updateSummary->setText(QString("%1 package update(s) are available.").arg(count));
            updateStatus("Review available updates in your desktop software center before installing.");
        }
        process->deleteLater();
    });
    connect(process, &QProcess::errorOccurred, this, [this, process](QProcess::ProcessError) {
        updateFinished = true;
        updateSummary->setText("Could not run pacman. Make sure the package manager is available.");
        updateStatus("Update check unavailable.");
        process->deleteLater();
    });
    process->start();
}

void Welcome::updateStatus(const QString &message, bool good) {
    status->setText(message);
    status->setStyleSheet(good ? "color:#36a77b" : "");
}

int Welcome::pageCount() const { return pages ? pages->count() : 0; }
QString Welcome::pageTitle(int index) const {
    static const QStringList names{"Overview", "System", "Updates", "Help & community"};
    return index >= 0 && index < names.size() ? names[index] : QString{};
}
bool Welcome::smokeReady() const {
    return pageCount() == 4 && !windowTitle().isEmpty() && findChild<QLabel *>("heroTitle") != nullptr;
}
}

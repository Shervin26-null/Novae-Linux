// SPDX-License-Identifier: GPL-3.0-or-later
#include "store.hpp"
#include <QApplication>
#include <QButtonGroup>
#include <QFileInfo>
#include <QGridLayout>
#include <QLabel>
#include <QLineEdit>
#include <QPainter>
#include <QProcess>
#include <QPushButton>
#include <QScrollArea>
#include <QScrollBar>
#include <QShortcut>
#include <QStyle>
#include <QSvgRenderer>
#include <QTimer>
#include <QVBoxLayout>

namespace novae {
namespace {
QLabel *label(const QString &text, const char *role) {
    auto *l = new QLabel(text);
    l->setTextFormat(Qt::PlainText);
    l->setObjectName(role);
    return l;
}

QPixmap raster(QSvgRenderer &svg, int size) {
    QPixmap pix(size * 2, size * 2);
    pix.fill(Qt::transparent);
    pix.setDevicePixelRatio(2);
    QPainter painter(&pix);
    svg.render(&painter, QRectF(0, 0, size, size));
    return pix;
}

QIcon icon(const char *path) {
    auto color = qApp->palette().color(QPalette::Window).lightness() < 128 ? "#bda2f2" : "#7343c3";
    QSvgRenderer svg(QString("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'>"
        "<path stroke='%1' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round' "
        "fill='none' d='%2'/></svg>").arg(color, path).toUtf8());
    return QIcon(raster(svg, 18));
}

constexpr const char *navPaths[] = {
    "M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z",
    "M4 13v7h16v-7 M12 3v12 M7 10l5 5 5-5",
    "M5 5h14v16H5z M9 5V3h6v2 M8 13l3 3 5-6",
    "M7 6l-5 6 5 6 M17 6l5 6-5 6 M14 3l-4 18",
    "M3 4h18v16H3z M7 9l3 3-3 3 M13 16h4",
    "M3 7l9-5 9 5v10l-9 5-9-5z M3 7l9 5 9-5 M12 12v10",
    "M3 5h18v14H3z M3 9h18 M6 7h1",
    "M5 16L17 4l3 3L8 19l-5 1z M14 7l3 3",
    "M4 6a8 3 0 1 0 16 0a8 3 0 1 0-16 0v12a8 3 0 1 0 16 0V6 M4 12a8 3 0 1 0 16 0",
    "M6 4v13 M4 19a2 2 0 1 0 4 0a2 2 0 1 0-4 0 M6 15Q18 15 18 7 M16 5a2 2 0 1 0 4 0a2 2 0 1 0-4 0",
    "M9 3h6 M10 3v7L4 20h16l-6-10V3 M8 14h8",
    "M7 18h11a4 4 0 0 0 0-8A7 7 0 0 0 5 9a5 5 0 0 0 2 9z",
    "M4 4v16 M9 4v16 M14 6l5 14"
};
static_assert(std::size(navPaths) == std::size(categories) + 3);

QString markStyle(size_t index, size_t length) {
    constexpr const char *inks[] = {"#8bbdff", "#c5a1ff", "#ffba62", "#7ce2d1", "#ff987b", "#f0b29e", "#86defa", "#a9df78"};
    constexpr const char *fills[] = {"#203653", "#392951", "#46351e", "#1a3b3e", "#492831", "#403035", "#183c51", "#283c2a"};
    const size_t i = index % std::size(inks);
    return QString("color:%1;background:%2;border-radius:11px;font-size:%3px;font-weight:750;")
        .arg(inks[i], fills[i]).arg(length > 2 ? 15 : 21);
}
}

QStringList kitIds(const Kit &kit) { return str(kit.packages).split(' ', Qt::SkipEmptyParts); }

Inventory readInventory(const QByteArray &output) {
    Inventory result;
    for (const auto &line : output.split('\n')) {
        const auto sep = line.indexOf(' ');
        if (sep > 0) result.insert(QString::fromUtf8(line.first(sep)), QString::fromUtf8(line.sliced(sep + 1)).trimmed());
    }
    return result;
}

Store::Store(const QString &iconPath) {
    setObjectName("store");
    setWindowTitle("Novae DevTools");
    setMinimumSize(820, 565);
    resize(1160, 792);
    auto *root = new QHBoxLayout(this);
    root->setContentsMargins(0, 0, 0, 0);
    root->setSpacing(0);
    auto *side = new QScrollArea;
    side->setFixedWidth(208);
    side->setWidgetResizable(true);
    side->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
    auto *rail = new QWidget;
    rail->setObjectName("rail");
    auto *nav = new QVBoxLayout(rail);
    nav->setContentsMargins(12, 24, 12, 16);
    nav->setSpacing(3);
    auto *brand = new QHBoxLayout;
    brand->setContentsMargins(9, 0, 0, 19);
    brand->setSpacing(10);
    auto *emblem = new QLabel;
    QSvgRenderer logo(iconPath);
    if (logo.isValid()) {
        emblem->setPixmap(raster(logo, 42));
        setWindowIcon(QIcon(raster(logo, 128)));
    } else {
        const auto terminal = icon(navPaths[4]);
        emblem->setPixmap(terminal.pixmap(42));
        setWindowIcon(terminal);
    }
    brand->addWidget(emblem);
    auto *wordmark = new QVBoxLayout;
    wordmark->setSpacing(0);
    wordmark->addWidget(label("NOVAE", "wordmark"));
    wordmark->addWidget(label("DevTools", "brand"));
    brand->addLayout(wordmark, 1);
    nav->addLayout(brand);
    auto *group = new QButtonGroup(this);
    auto tab = [&](QString name) {
        const int i = int(tabs.size());
        auto *b = new QPushButton(icon(navPaths[i]), "  " + name.replace("&", "&&"));
        b->setIconSize(QSize(18,18));
        b->setObjectName("nav");
        b->setCheckable(true);
        group->addButton(b, i);
        tabs.push_back(b);
        nav->addWidget(b);
    };
    tab("Explore"); tab("Installed"); tab("Selected");
    nav->addSpacing(14);
    nav->addWidget(label("CATEGORIES", "legend"));
    for (auto category : categories) tab(str(category));
    nav->addStretch();
    side->setWidget(rail);
    root->addWidget(side);
    connect(group, &QButtonGroup::idClicked, this, &Store::choose);

    auto *main = new QVBoxLayout;
    main->setSpacing(0);
    root->addLayout(main, 1);
    auto *head = new QVBoxLayout;
    head->setContentsMargins(24, 23, 24, 15);
    main->addLayout(head);
    auto *row = new QHBoxLayout;
    row->setSpacing(10);
    auto *intro = new QVBoxLayout;
    intro->setSpacing(3);
    title = label("Explore", "heading");
    intro->addWidget(title);
    summary = label("", "hint");
    intro->addWidget(summary);
    row->addLayout(intro, 1);
    search = new QLineEdit;
    search->setObjectName("search");
    search->setClearButtonEnabled(true);
    search->setMinimumWidth(238);
    search->setMaximumWidth(322);
    search->setAccessibleName("Search tools");
    search->setPlaceholderText("Search tools or packages    Ctrl+K");
    search->addAction(icon("M17 10a7 7 0 1 1-14 0a7 7 0 1 1 14 0 M15 15l6 6"), QLineEdit::LeadingPosition);
    row->addWidget(search, 1);
    reload = new QPushButton(icon("M20 5v6h-6 M4 19v-6h6 M20 11A8 8 0 0 0 5 7 M4 13a8 8 0 0 0 15 4"), "");
    reload->setFixedSize(40,40);
    reload->setToolTip("Refresh installed packages (Ctrl+R)");
    reload->setAccessibleName("Refresh installed packages");
    reload->setShortcut(QKeySequence("Ctrl+R"));
    row->addWidget(reload);
    head->addLayout(row);
    connect(reload, &QPushButton::clicked, this, &Store::refresh);
    connect(new QShortcut(QKeySequence("Ctrl+K"), this), &QShortcut::activated, search, [this]{
        search->setFocus(); search->selectAll();
    });
    connect(search, &QLineEdit::textChanged, this, [this]{ populate(true); });
    notice = label("", "notice");
    notice->setWordWrap(true);
    notice->hide();
    head->addWidget(notice);

    kitPanel = new QWidget;
    auto *kitLayout = new QGridLayout(kitPanel);
    kitLayout->setContentsMargins(0, 12, 0, 0);
    kitLayout->setSpacing(7);
    head->addWidget(kitPanel);
    for (const Kit &kit : kits) {
        auto *b = new QPushButton("+  " + str(kit.name));
        b->setObjectName("kit");
        b->setAccessibleName("Add " + str(kit.name) + " kit");
        auto ids = kitIds(kit);
        b->setToolTip("Add missing packages\n" + ids.join(", "));
        kitsButtons.push_back(b);
        connect(b, &QPushButton::clicked, this, [this, ids]{
            for (const auto &id : ids) if (!installed.contains(id)) selected.insert(id);
            populate();
        });
    }

    area = new QScrollArea;
    area->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
    area->setWidgetResizable(true);
    area->viewport()->setObjectName("viewport");
    auto *container = new QWidget;
    container->setObjectName("list");
    grid = new QGridLayout(container);
    grid->setContentsMargins(24, 2, 20, 20);
    grid->setSpacing(14);
    grid->setAlignment(Qt::AlignTop);
    area->setWidget(container);
    main->addWidget(area, 1);
    empty = new QWidget(container);
    auto *placeholder = new QVBoxLayout(empty);
    placeholder->setContentsMargins(16, 68, 16, 20);
    emptyMessage = label("", "hint");
    emptyMessage->setWordWrap(true);
    emptyMessage->setAlignment(Qt::AlignCenter);
    placeholder->addWidget(emptyMessage);
    auto *reset = new QPushButton("Explore all tools");
    placeholder->addWidget(reset, 0, Qt::AlignCenter);
    connect(reset, &QPushButton::clicked, this, [this]{ choose(0); });

    auto *footer = new QWidget;
    footer->setObjectName("footer");
    auto *bar = new QHBoxLayout(footer);
    bar->setContentsMargins(24, 13, 24, 13);
    selection = label("", "selection");
    bar->addWidget(selection);
    bar->addStretch();
    clear = new QPushButton("Clear");
    clear->setObjectName("clear");
    bar->addWidget(clear);
    install = new QPushButton("Review && install");
    install->setObjectName("primary");
    bar->addWidget(install);
    main->addWidget(footer);
    connect(clear, &QPushButton::clicked, this, [this]{ selected.clear(); populate(); });
    connect(install, &QPushButton::clicked, this, &Store::review);

    for (const auto &tool : catalog) buildCard(tool, cards.size());
    area->viewport()->installEventFilter(this);
    choose(0);
}

void Store::buildCard(const Tool &tool, size_t index) {
    auto *frame = new QFrame(area->widget());
    frame->setObjectName("card");
    frame->setSizePolicy(QSizePolicy::Ignored, QSizePolicy::Preferred);
    frame->setMinimumHeight(172);
    auto *layout = new QVBoxLayout(frame);
    layout->setContentsMargins(16, 16, 16, 13);
    layout->setSpacing(9);
    auto *top = new QHBoxLayout;
    top->setSpacing(12);
    auto *mark = label(str(tool.mark), "mark");
    mark->setFixedSize(44, 44);
    mark->setAlignment(Qt::AlignCenter);
    mark->setStyleSheet(markStyle(index, tool.mark.size()));
    top->addWidget(mark);
    auto *words = new QVBoxLayout;
    words->setSpacing(2);
    auto *name = label(str(tool.label), "name");
    name->setWordWrap(true);
    words->addWidget(name);
    auto *pkg = label(str(tool.id), "package");
    pkg->setTextInteractionFlags(Qt::TextSelectableByMouse);
    words->addWidget(pkg);
    top->addLayout(words, 1);
    layout->addLayout(top);
    auto *desc = label(str(tool.description), "desc");
    desc->setWordWrap(true);
    layout->addWidget(desc, 1, Qt::AlignTop);
    auto *bottom = new QHBoxLayout;
    bottom->setSpacing(5);
    auto *status = label("", "category");
    status->setSizePolicy(QSizePolicy::Ignored, QSizePolicy::Preferred);
    bottom->addWidget(status, 1);
    auto *add = new QPushButton;
    add->setObjectName("add");
    add->setProperty("package", str(tool.id));
    add->setCheckable(true);
    bottom->addWidget(add);
    layout->addLayout(bottom);
    cards.push_back({str(tool.id), str(tool.category),
        str(tool.label) + ' ' + str(tool.id) + ' ' + str(tool.category) + ' ' + str(tool.description),
        frame, status, add});
    connect(add, &QPushButton::clicked, this, [this, index](bool on) {
        const auto &card = cards.at(index);
        if (on) selected.insert(card.id);
        else selected.remove(card.id);
        if (page == 2) populate();
        else { updateCard(card); updateSelection(); }
    });
}

void Store::updateCard(const Card &card) {
    const bool present = installed.contains(card.id);
    const bool chosen = selected.contains(card.id);
    if (card.body->property("chosen").toBool() != chosen) {
        card.body->setProperty("chosen", chosen);
        card.body->style()->unpolish(card.body);
        card.body->style()->polish(card.body);
        card.body->update();
    }
    const auto version = installed.value(card.id);
    card.status->setText(present ? card.status->fontMetrics().elidedText(version, Qt::ElideRight, 106) : card.category);
    card.status->setToolTip(present ? "Installed version " + version : card.category);
    card.button->setEnabled(loaded && !present);
    card.button->setChecked(chosen);
    card.button->setText(present ? "✓  Installed" : chosen ? "✓  Selected" : "+  Add");
    card.button->setMinimumWidth(card.button->fontMetrics().horizontalAdvance(card.button->text()) + 31);
    card.button->setAccessibleName((present ? "Installed " : chosen ? "Deselect " : "Add ") + card.id);
}

void Store::updateSelection() {
    const auto n = selected.size();
    tabs[2]->setText(n ? QString("  Selected  (%1)").arg(n) : "  Selected");
    selection->setText(n ? QString("%1 %2 selected").arg(n).arg(n == 1 ? "tool" : "tools") :
                           "Choose tools or add a starter kit");
    clear->setVisible(n != 0);
    install->setEnabled(loaded && n != 0);
    for (size_t i = 0; i < kitsButtons.size(); ++i)
        kitsButtons[i]->setEnabled(loaded && std::ranges::any_of(kitIds(kits[i]), [this](const QString &id){
            return !installed.contains(id) && !selected.contains(id);
        }));
}

void Store::updateKits() {
    auto *layout = static_cast<QGridLayout *>(kitPanel->layout());
    while (layout->count()) delete layout->takeAt(0);
    const int across = width() < 995 ? 4 : int(std::size(kits));
    for (int i = 0; i < int(kitsButtons.size()); ++i)
        layout->addWidget(kitsButtons[i], i / across, i % across);
}

void Store::choose(int index) {
    page = index;
    tabs[index]->setChecked(true);
    title->setText(page == 0 ? "Explore" : page == 1 ? "Installed" :
                   page == 2 ? "Selected" : str(categories[page - 3]));
    const QSignalBlocker block(search);
    search->clear();
    populate(true);
}

void Store::populate(bool scrollToTop) {
    const auto terms = search->text().simplified().split(' ', Qt::SkipEmptyParts);
    updateKits();
    kitPanel->setVisible(page == 0 && terms.isEmpty());
    while (grid->count()) delete grid->takeAt(0);
    for (int i = 0; i < columns; ++i) grid->setColumnStretch(i, 0);
    columns = std::clamp((area->viewport()->width() - 30) / 280, 1, 6);
    for (int i = 0; i < columns; ++i) grid->setColumnStretch(i, 1);
    results = 0;
    for (const Card &c : cards) {
        const bool matches = (page == 0 || (page == 1 && installed.contains(c.id)) ||
            (page == 2 && selected.contains(c.id)) || (page >= 3 && c.category == str(categories[page-3]))) &&
            std::ranges::all_of(terms, [&](const auto &term) { return c.searchable.contains(term, Qt::CaseInsensitive); });
        c.body->setVisible(matches);
        if (matches) {
            updateCard(c);
            grid->addWidget(c.body, results / columns, results % columns);
            ++results;
        }
    }
    summary->setText(QString("%1 %2").arg(results).arg(results == 1 ? "developer tool" : "developer tools"));
    empty->setVisible(!results);
    if (!results) {
        emptyMessage->setText(!terms.isEmpty() ? "No tools match your search." :
            page == 2 ? "Add tools from Explore to review them here." :
            !loaded ? "The installed package list is unavailable." : "No catalog tools are installed.");
        grid->addWidget(empty, 0, 0, 1, columns);
    }
    updateSelection();
    if (scrollToTop) area->verticalScrollBar()->setValue(0);
}

bool Store::eventFilter(QObject *watched, QEvent *event) {
    if (watched == area->viewport() && event->type() == QEvent::Resize) {
        const auto w = area->viewport()->width();
        if (columns != std::clamp((w - 30) / 280, 1, 6)) populate();
        else updateKits();
    }
    return QWidget::eventFilter(watched, event);
}

void Store::showInventory(Inventory packages, const QString &error) {
    installed = std::move(packages);
    for (auto it = installed.cbegin(); it != installed.cend(); ++it) selected.remove(it.key());
    loaded = error.isEmpty();
    busy = false;
    reload->setEnabled(true);
    notice->setText(error);
    notice->setVisible(!loaded);
    populate();
}

void Store::refresh() {
    if (busy) return;
    busy = true;
    loaded = false;
    reload->setEnabled(false);
    notice->setText("Checking installed packages…");
    notice->show();
    populate();
    auto *query = new QProcess(this);
    connect(query, &QProcess::errorOccurred, this, [this, query](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            showInventory({}, "Could not start pacman. Restore the package manager and refresh.");
            query->deleteLater();
        }
    });
    connect(query, &QProcess::finished, this, [this, query](int code, QProcess::ExitStatus exit) {
        if (code == 0 && exit == QProcess::NormalExit)
            showInventory(readInventory(query->readAllStandardOutput()));
        else showInventory({}, "Cannot read the package database. Check pacman and refresh.");
        query->deleteLater();
    });
    query->start(managerPath, {"-Q", "--color", "never"});
}

void Store::review() {
    if (!loaded || selected.isEmpty()) return;
    auto ids = selected.values();
    ids.sort();
    Review dialog(ids, this);
    dialog.exec();
    if (dialog.started) refresh();
}
}

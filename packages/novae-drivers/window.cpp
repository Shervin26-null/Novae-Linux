// SPDX-License-Identifier: GPL-3.0-or-later
#include "window.hpp"
#include "review.hpp"
#include <QApplication>
#include <QButtonGroup>
#include <QFutureWatcher>
#include <QLabel>
#include <QLineEdit>
#include <QMessageBox>
#include <QPainter>
#include <QPushButton>
#include <QScrollArea>
#include <QScrollBar>
#include <QShortcut>
#include <QSvgRenderer>
#include <QVBoxLayout>
#include <QtConcurrent/QtConcurrentRun>

namespace novae {
namespace {
// Keep wrapped device names and log messages legible at narrow window sizes.
class RowText final : public QLabel {
public:
    explicit RowText(const QString &value,const char *role):QLabel(value) {
        setObjectName(role);
        setTextFormat(Qt::PlainText);
        setWordWrap(true);
        setSizePolicy(QSizePolicy::Ignored,QSizePolicy::Preferred);
    }
protected:
    void resizeEvent(QResizeEvent *event) override {
        QLabel::resizeEvent(event);
        const int lines=heightForWidth(width());
        if (lines>0 && minimumHeight()!=lines) setMinimumHeight(lines);
    }
};
QLabel *label(const QString &text,const char *role) {
    auto *l=new QLabel(text);
    l->setObjectName(role);
    l->setTextFormat(Qt::PlainText);
    return l;
}
QPixmap raster(QSvgRenderer &svg,int n) {
    QPixmap pm(n*2,n*2);
    pm.fill(Qt::transparent);pm.setDevicePixelRatio(2);
    QPainter p(&pm); svg.render(&p,QRectF(0,0,n,n));
    return pm;
}
QPixmap icon(const QString &type, const QString &color) {
    static const QHash<QString,QString> paths={
        {"Graphics","M3 4h18v13H3z M12 17v4 M7 21h10 M7 9h4v4H7z M15 9h2 M15 12h2"},
        {"Wireless","M3 8q9-8 18 0 M6 12q6-5 12 0 M9 16q3-3 6 0 M11 20h2"},
        {"Ethernet","M3 4h18v13h-5v3H8v-3H3z M7 4v5 M10 4v5 M14 4v5 M17 4v5"},
        {"Audio","M3 9h4l5-5v16l-5-5H3z M16 9q3 3 0 6 M19 6q6 6 0 12"},
        {"Lighting","M17 13a7 7 0 1 0-10 0l2 4h6z M10 21h4 M12 17v-6 M10 9l2 2 2-2"},
        {"Bluetooth","M6 6l12 11-6 5V2l6 5L6 18"},
        {"Refresh","M20 4v6h-6 M4 20v-6h6 M20 10A8 8 0 0 0 5 7 M4 14a8 8 0 0 0 15 3"},
        {"Find","M17 10a7 7 0 1 1-14 0a7 7 0 1 1 14 0 M15 15l6 6"},
        {"Mandatory","M12 3 2 21h20z M12 10v4 M12 17v.4"},
        {"Optional","M12 2l2.7 7.3L22 12l-7.3 2.7L12 22l-2.7-7.3L2 12l7.3-2.7Z"},
        {"Not needed","M21 12a9 9 0 1 1-18 0a9 9 0 1 1 18 0 M8 12l3 3 5-6"}
    };
    const QString path=paths.value(type,"M5 5h14v14H5z M9 9h6v6H9z M9 2v3 M15 2v3 M9 19v3 M15 19v3 M2 9h3 M2 15h3 M19 9h3 M19 15h3");
    QSvgRenderer svg(QString("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'>"
        "<path d='%1' stroke='%2' stroke-width='1.8' stroke-linejoin='round' stroke-linecap='round' fill='none'/></svg>")
        .arg(path,color).toUtf8());
    return raster(svg,24);
}
constexpr const char *names[]={"Mandatory","Optional","Not needed"};
}

Window::Window(bool night,const QString &logo) {
    setObjectName("root");
    setWindowTitle("Novae Drivers");
    setMinimumSize(740,540); resize(946,710);
    const auto accent=night?"#c6a9ff":"#6035b4";
    inks={night?"#ffbb86":"#a44714",accent,night?"#76dec0":"#067252"};
    QString css=R"(
      QWidget#root,QDialog{background:@bg;}
      QWidget{color:@text;font-size:13px;}
      QLabel,QScrollArea,QWidget#list,QWidget#viewport{border:0;background:transparent;}
      QLabel#title{font-size:25px;font-weight:750;}
      QLabel#hint,QLabel#subtitle{color:@sub;}
      QLabel#notice{color:@accent;}
      QLabel#name,QLabel#reviewTitle{font-size:15px;font-weight:650;}
      QLabel#count{font-weight:600;}
      QLabel#pkg{color:@accent;font-family:monospace;font-size:12px;}
      QLabel#tile{background:@tile;border-radius:12px;}
      QFrame#device,QPushButton,QLineEdit,QPlainTextEdit{
          background:@panel;border:1px solid @edge;border-radius:10px;padding:9px 14px;}
      QFrame#device{padding:0px;border-radius:13px;}
      QFrame#device[chosen=true]{border:1px solid @accent;}
      QPlainTextEdit{font-family:monospace;}
      QPushButton{font-weight:600;}
      QPushButton#tab{font-size:15px;text-align:left;padding:16px;}
      QPushButton#tab:checked,QPushButton#choose{background:@tile;color:@accent;border-color:@accent;}
      QPushButton#primary,QPushButton#choose:checked{background:#7240d0;color:white;border:1px solid #9363eb;}
      QPushButton#primary:disabled{background:@edge;border-color:@edge;color:@sub;}
      QPushButton:hover,QPushButton:focus,QLineEdit:focus{border-color:@accent;}
      QPushButton#clear{background:transparent;border:0;color:@sub;}
      QLabel#ok{font-weight:600;color:@green;}
      QLabel#check{font-weight:600;color:@warn;}
      QScrollBar:vertical{width:7px;background:transparent;}
      QScrollBar::handle:vertical{background:@edge;min-height:35px;border-radius:3px;}
      QScrollBar::add-line:vertical,QScrollBar::sub-line:vertical{height:0px;}
      QScrollBar::add-page:vertical,QScrollBar::sub-page:vertical{background:transparent;}
    )";
    setStyleSheet(css.replace("@bg",night?"#12121c":"#f6f5fb").replace("@text",night?"#f6f3ff":"#262034")
        .replace("@panel",night?"#1e1e2b":"#ffffff").replace("@edge",night?"#383748":"#dcdbe8")
        .replace("@sub",night?"#b8b6ce":"#615d73").replace("@tile",night?"#32264c":"#eee8fd")
        .replace("@accent",accent).replace("@green",inks[2]).replace("@warn",inks[0]));
    auto *body=new QVBoxLayout(this);
    body->setContentsMargins(25,23,22,18);body->setSpacing(15);
    auto *head=new QHBoxLayout;
    head->setSpacing(13);
    QSvgRenderer svg(logo);
    auto *image=label("","logo");
    if (svg.isValid()) {
        setWindowIcon(QIcon(raster(svg,128)));
        image->setPixmap(raster(svg,54));
    }
    head->addWidget(image);
    auto *words=new QVBoxLayout;
    words->setSpacing(3);
    words->addWidget(label("Novae Drivers","title"));
    subtitle=label("Scanning this computer…","subtitle");
    words->addWidget(subtitle);
    head->addLayout(words,1);
    reload=new QPushButton(QIcon(icon("Refresh",accent)),"  Rescan");
    reload->setShortcut(QKeySequence("Ctrl+R"));
    reload->setToolTip("Detect hardware again (Ctrl+R)");
    head->addWidget(reload);
    connect(reload,&QPushButton::clicked,this,&Window::refresh);
    body->addLayout(head);
    notice=label("","notice");
    notice->setWordWrap(true);notice->hide();body->addWidget(notice);
    auto *filters=new QHBoxLayout;
    filters->setSpacing(12);
    auto *buttons=new QButtonGroup(this);
    for (int i=0;i<3;++i) {
        auto *b=new QPushButton(QIcon(icon(names[i],inks[i])),names[i]);
        b->setIconSize(QSize(22,22));b->setObjectName("tab");b->setCheckable(true);
        b->setAccessibleName(names[i]);
        b->setCursor(Qt::PointingHandCursor);
        buttons->addButton(b,i);tabs[i]=b;filters->addWidget(b,1);
    }
    connect(buttons,&QButtonGroup::idClicked,this,[this](int index){
        group=index;search->clear();display(true);
    });
    body->addLayout(filters);
    auto *tools=new QHBoxLayout;
    caption=label("","hint");caption->setWordWrap(true);
    tools->addWidget(caption,1);
    search=new QLineEdit;
    search->setObjectName("search");
    search->setClearButtonEnabled(true);
    search->setPlaceholderText("Search this group    Ctrl+K");
    search->setAccessibleName("Filter current driver group");
    search->setFixedWidth(249);
    search->addAction(QIcon(icon("Find",accent)),QLineEdit::LeadingPosition);
    connect(search,&QLineEdit::textChanged,this,[this]{display(true);});
    connect(new QShortcut(QKeySequence("Ctrl+K"),this),&QShortcut::activated,this,[this]{search->setFocus();search->selectAll();});
    tools->addWidget(search);
    body->addLayout(tools);
    area=new QScrollArea;
    area->setWidgetResizable(true);
    area->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
    area->viewport()->setObjectName("viewport");
    auto *container=new QWidget;
    container->setObjectName("list");
    rows=new QVBoxLayout(container);
    rows->setContentsMargins(0,0,6,0);rows->setSpacing(10);
    rows->setAlignment(Qt::AlignTop);
    rows->setSizeConstraint(QLayout::SetMinimumSize);
    area->setWidget(container); body->addWidget(area,1);
    auto *bar=new QHBoxLayout;
    count=label("","count");bar->addWidget(count,1);
    clear=new QPushButton("Clear"); clear->setObjectName("clear");
    connect(clear,&QPushButton::clicked,this,[this]{selected.clear();display();});
    bar->addWidget(clear);
    install=new QPushButton("Review && install");
    install->setObjectName("primary");
    connect(install,&QPushButton::clicked,this,[this]{
        if (selected.isEmpty() || busy || !data.error.isEmpty()) return;
        auto list=selected.values();list.sort();
        Review dialog(list,this);
        dialog.exec();
        if (dialog.started) refresh();
    });
    bar->addWidget(install);body->addLayout(bar);
    updateCart();
}

void Window::refresh() {
    if (busy) return;
    busy=true;reload->setEnabled(false);selected.clear();
    subtitle->setText("Reading devices and installed packages…");
    for (auto *b:tabs) b->setEnabled(false);
    notice->hide();area->setEnabled(false);updateCart();
    auto *watcher=new QFutureWatcher<Scan>(this);
    connect(watcher,&QFutureWatcher<Scan>::finished,this,[this,watcher]{
        showResults(watcher->result());watcher->deleteLater();
    });
    watcher->setFuture(QtConcurrent::run(scanHost));
}

void Window::showResults(Scan scan) {
    busy=false;data=std::move(scan);selected.clear();
    reload->setEnabled(true);area->setEnabled(true);search->clear();
    int totals[3]={};
    for (auto &row:data.items) ++totals[row.group];
    for (int i=0;i<3;++i) {
        tabs[i]->setEnabled(true);
        tabs[i]->setText(QString("   %1    %2").arg(names[i]).arg(totals[i]));
    }
    group=totals[0]?0:totals[1]?1:totals[2]?2:0;
    tabs[group]->setChecked(true);
    subtitle->setText(data.error.isEmpty()? QString("Hardware scan   ·   %1 devices   ·   %2 checks").arg(data.devices).arg(data.items.size())
        : "Scan unavailable");
    QString msg=data.error;
    if (msg.isEmpty() && data.noBus) msg="PCI and USB inventory is unavailable. Results are incomplete.";
    if (msg.isEmpty() && data.live) msg="Live session. Installed packages will disappear after reboot. Run Drivers again after installation.";
    notice->setText(msg);notice->setVisible(!msg.isEmpty());
    display(true);
}

void Window::updateCart() {
    const auto n=selected.size();
    count->setText(n ? QString("%1 %2 selected").arg(n).arg(n==1?"package":"packages") : "No packages selected");
    auto names=selected.values();names.sort();count->setToolTip(names.join(", "));
    clear->setVisible(n>0);install->setEnabled(n>0 && !busy && data.error.isEmpty());
}

void Window::display(bool top) {
    while (auto *entry=rows->takeAt(0)) {
        auto *old=entry->widget();old->hide();old->deleteLater();delete entry;
    }
    constexpr const char *explain[]={"Missing core packages or devices that need attention.",
        "Extra features for detected hardware. Select only what you use.",
        "Active drivers, installed packages and unsuitable alternatives."};
    caption->setText(explain[group]);
    const auto term=search->text().trimmed();
    for (const auto &row:data.items) {
        if (row.group!=group || !(row.name+" "+row.type+" "+row.reason+" "+row.packages.join(' ')).contains(term,Qt::CaseInsensitive)) continue;
        auto *card=new QFrame;
        card->setObjectName("device");
        auto *line=new QHBoxLayout(card);
        line->setContentsMargins(17,14,17,14);line->setSpacing(15);
        auto *pic=label("","tile");pic->setPixmap(icon(row.type,inks[group]));
        pic->setFixedSize(44,44);pic->setAlignment(Qt::AlignCenter);pic->setToolTip(row.type);
        line->addWidget(pic);
        auto *text=new QVBoxLayout;
        text->setSpacing(4);
        text->addWidget(new RowText(row.name,"name"));
        text->addWidget(new RowText(row.reason,"hint"));
        if (!row.packages.isEmpty()) {
            auto *pkg=new RowText(row.packages.join("   ·   "),"pkg");
            pkg->setTextInteractionFlags(Qt::TextSelectableByMouse);
            text->addWidget(pkg);
        }
        line->addLayout(text,1);
        if (!row.packages.isEmpty()) {
            const bool checked=std::ranges::all_of(row.packages,[this](const auto &id){return selected.contains(id);});
            card->setProperty("chosen",checked);
            auto *b=new QPushButton(checked?"✓  Selected":"+  Select");
            b->setMinimumWidth(109);b->setCheckable(true);b->setChecked(checked);
            b->setObjectName("choose");b->setProperty("packages",row.packages);
            b->setAccessibleName((checked?"Deselect ":"Select ")+row.name);
            b->setCursor(Qt::PointingHandCursor);
            line->addWidget(b);
            connect(b,&QPushButton::clicked,this,[this,pkgs=row.packages](bool on){
                for (const auto &id:pkgs) {
                    if (on) selected.insert(id);else selected.remove(id);
                }
                display();
            });
        } else if (group==Mandatory) {
            line->addWidget(label("Check device","check"));
        } else line->addWidget(label(row.reason.startsWith("Active")?"✓  Active":
            row.reason.startsWith("Installed")?"✓  Installed":"No action","ok"));
        rows->addWidget(card);
    }
    if (rows->count()==0) {
        QString text=term.isEmpty()?(data.items.isEmpty()?"No matching hardware information available.":
            group==0?"No mandatory actions found for the devices checked.":"No items in this group."):"No matching results in this group.";
        auto *empty=label(text,"hint");empty->setAlignment(Qt::AlignCenter);empty->setMinimumHeight(140);rows->addWidget(empty);
    }
    if (top) area->verticalScrollBar()->setValue(0);
    updateCart();
}
}

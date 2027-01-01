// SPDX-License-Identifier: GPL-3.0-only
#include <QApplication>
#include <QComboBox>
#include <QDir>
#include <QFile>
#include <QFormLayout>
#include <QFrame>
#include <QGroupBox>
#include <QHBoxLayout>
#include <QIcon>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLabel>
#include <QLineEdit>
#include <QListWidget>
#include <QMessageBox>
#include <QProcess>
#include <QPushButton>
#include <QScreen>
#include <QSpinBox>
#include <QStandardPaths>
#include <QTimer>
#include <QVBoxLayout>

namespace {
QLabel *label(const QString &text, const char *role = "body") {
    auto *w = new QLabel(text);
    w->setTextFormat(Qt::PlainText);
    w->setWordWrap(true);
    w->setObjectName(role);
    return w;
}

bool useDark() {
    QFile mode(QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + "/novae/mode");
    if (mode.open(QIODevice::ReadOnly)) return mode.readAll().trimmed() == "dark";
    return qApp->palette().color(QPalette::Window).lightness() < 128;
}

class Manager final : public QWidget {
    QProcess job;
    QLabel *state = label("Status unknown", "state");
    QLabel *feedback = label("Check status to see active rules. Administrator authorization is required.", "hint");
    QPushButton *refresh = new QPushButton("Check status");
    QPushButton *toggle = new QPushButton;
    QPushButton *add = new QPushButton("Review rule");
    QPushButton *remove = new QPushButton("Remove selected");
    QListWidget *list = new QListWidget;
    QComboBox *action = new QComboBox, *protocol = new QComboBox, *direction = new QComboBox;
    QSpinBox *port = new QSpinBox;
    QLineEdit *address = new QLineEdit;
    QString digest;
    bool active = false;
    bool known = false;

    void controls(bool busy) {
        refresh->setEnabled(!busy);
        toggle->setEnabled(known && !busy);
        add->setEnabled(known && !busy);
        remove->setEnabled(!busy && known && active && list->currentRow() >= 0);
        toggle->setText(active ? "Disable firewall" : "Enable firewall");
    }
    void fail(const QString &reason) {
        known = false;
        state->setText("Status unknown");
        feedback->setText(reason.left(450));
        list->clear();
        controls(false);
    }
    void run(const QStringList &args) {
        if (job.state() != QProcess::NotRunning) return;
        feedback->setText("Waiting for authorization and firewall status…");
        controls(true);
        job.start("/usr/bin/pkexec", QStringList{"/usr/lib/flamewall/manage"} + args);
    }
    void confirm(QString title, QString detail, const QStringList &args) {
        QMessageBox box(QMessageBox::Warning, title, "", QMessageBox::Ok | QMessageBox::Cancel, this);
        box.setTextFormat(Qt::PlainText);
        box.setText(detail);
        box.setDefaultButton(QMessageBox::Cancel);
        box.button(QMessageBox::Ok)->setText("Apply");
        if (box.exec() == QMessageBox::Ok) run(args);
    }
    void review() {
        const QString verb = action->currentText().toLower();
        const QString dir = direction->currentIndex() == 0 ? "in" : "out";
        const QString proto = protocol->currentText().toLower();
        const QString n = QString::number(port->value());
        QString peer = address->text().trimmed();
        if (peer.isEmpty()) peer = "any";
        if (verb == "limit" && (dir != "in" || proto != "tcp")) {
            feedback->setText("Rate limits are available for incoming TCP connections.");
            return;
        }
        confirm("Add firewall rule", QString("%1 %2 %3 traffic on port %4 %5 %6?\n\n%7")
            .arg(action->currentText(), direction->currentText().toLower(), protocol->currentText(), n,
                 dir == "in" ? "from" : "to", peer == "any" ? "any address" : peer,
                 active ? "This change takes effect immediately." : "This rule will take effect when Flamewall is enabled."),
            {"add", verb, dir, proto, n, peer});
    }

public:
    Manager() {
        setWindowTitle("Flamewall Manager");
        setWindowIcon(QIcon::fromTheme("flamewall-manager"));
        resize(900, 590);
        auto *root = new QVBoxLayout(this);
        root->setContentsMargins(26,22,26,20);
        root->setSpacing(14);
        auto *header = new QHBoxLayout;
        auto *icon = new QLabel;
        icon->setPixmap(windowIcon().pixmap(50,50));
        header->addWidget(icon);
        auto *titles = new QVBoxLayout;
        titles->addWidget(label("NOVAE   /   NETWORK SECURITY", "kicker"));
        titles->addWidget(label("Flamewall Manager", "title"));
        header->addLayout(titles,1);
        header->addWidget(refresh);
        root->addLayout(header);
        auto *panel = new QFrame;
        panel->setObjectName("panel");
        auto *row = new QHBoxLayout(panel);
        row->setContentsMargins(18,14,18,14);
        row->addWidget(state,1);
        row->addWidget(toggle);
        root->addWidget(panel);
        auto *columns = new QHBoxLayout;
        columns->setSpacing(18);
        auto *rules = new QVBoxLayout;
        rules->addWidget(label("Network rules","heading"));
        list->setAlternatingRowColors(true);
        list->setWordWrap(true);
        rules->addWidget(list,1);
        rules->addWidget(remove,0,Qt::AlignLeft);
        columns->addLayout(rules,3);
        auto *newRule = new QVBoxLayout;
        newRule->addWidget(label("Add a rule","heading"));
        auto *form = new QFormLayout;
        form->setSpacing(10);
        form->setFieldGrowthPolicy(QFormLayout::AllNonFixedFieldsGrow);
        action->addItems({"Allow","Deny","Reject","Limit"});
        direction->addItems({"Incoming","Outgoing"});
        protocol->addItems({"TCP","UDP"});
        port->setRange(1,65535);
        port->setValue(443);
        address->setPlaceholderText("Any IP or CIDR");
        address->setMaxLength(64);
        form->addRow("&Action",action);
        form->addRow("&Direction",direction);
        form->addRow("&Protocol",protocol);
        form->addRow("Destination &port",port);
        form->addRow("&Remote IP",address);
        newRule->addLayout(form);
        newRule->addWidget(label("An empty address matches any remote host. Review the rule before applying it.","hint"));
        newRule->addStretch();
        newRule->addWidget(add);
        add->setObjectName("primary");
        columns->addLayout(newRule,2);
        root->addLayout(columns,1);
        root->addWidget(feedback);
        const bool dark = useDark();
        setStyleSheet(QString(R"(
            QWidget {color:%1; background:%2; font-size:14px;}
            #panel, QListWidget {background:%3; border:1px solid %4; border-radius:14px;}
            QLabel {background:transparent;}
            #title {font-size:26px; font-weight:700;}
            #heading,#state {font-size:17px; font-weight:650;}
            #kicker {letter-spacing:1.6px; color:%5; font-size:10px; font-weight:700;}
            #hint {color:%6; font-size:13px;}
            QLineEdit,QSpinBox,QComboBox,QPushButton {padding:8px; background:%3; border:1px solid %4; border-radius:8px;}
            QPushButton {font-weight:600; padding:9px 14px;}
            QPushButton#primary:enabled {background:#6637be; color:white; border-color:#915fe8;}
            QPushButton:disabled {color:%6;}
            QPushButton:hover:enabled, QLineEdit:focus,QComboBox:focus,QSpinBox:focus {border-color:%5;}
            QListWidget {alternate-background-color:%2; padding:7px;}
            QListWidget::item {padding:10px; border-radius:6px;}
            QListWidget::item:selected {background:#6637be; color:white;}
        )").arg(dark?"#f5f3fc":"#201a35",dark?"#11111a":"#f7f7fc",
                dark?"#1e1e2b":"white",dark?"#443858":"#dcd9e9",
                dark?"#c4a4ff":"#6131bc",dark?"#b0aec6":"#625976"));
        connect(refresh,&QPushButton::clicked,this,[this]{run({"status"});});
        connect(toggle,&QPushButton::clicked,this,[this]{
            confirm(toggle->text(),active ?
                "Disable Flamewall? Your saved rules will stop protecting this computer." :
                "Enable Flamewall? This may interrupt remote access. Allow your SSH port first if you use it.",
                {active ? "disable" : "enable"});
        });
        connect(add,&QPushButton::clicked,this,[this]{review();});
        connect(list,&QListWidget::currentRowChanged,this,[this]{controls(job.state()!=QProcess::NotRunning);});
        connect(remove,&QPushButton::clicked,this,[this]{
            if (auto *item = list->currentItem()) {
                confirm("Remove firewall rule","Delete this one numbered rule?\n\n" + item->text() +
                        "\n\nThe other IP family may have its own rule.",
                        {"delete",item->data(Qt::UserRole).toString(),digest});
            }
        });
        connect(&job,&QProcess::errorOccurred,this,[this](QProcess::ProcessError e){
            if (e == QProcess::FailedToStart) fail("Cannot start pkexec. Check the Polkit installation.");
        });
        connect(&job,&QProcess::finished,this,[this](int code,QProcess::ExitStatus exit){
            if (exit != QProcess::NormalExit || code != 0) {
                QString error=QString::fromUtf8(job.readAllStandardError()).trimmed();
                fail(code==126 ? "Authorization cancelled." :
                     error.isEmpty() ? "Authorization or operation failed. Refresh to check the current status." : error);
                return;
            }
            if (!load(job.readAllStandardOutput())) fail("Unexpected status response. Refresh to check the current rules.");
        });
        controls(false);
    }
    bool load(const QByteArray &data) {
        const auto result=QJsonDocument::fromJson(data).object();
        if (!result.value("active").isBool() || !result.value("rules").isArray()) return false;
        known = true;
        active = result.value("active").toBool();
        digest = result.value("digest").toString();
        state->setText(active ? "Firewall active" : "Firewall inactive");
        list->clear();
        for (auto v:result.value("rules").toArray()) {
            auto rule = v.toObject();
            int number = rule.value("number").toInt();
            auto *item = new QListWidgetItem(QString("%1    %2").arg(number).arg(rule.value("text").toString()),list);
            item->setData(Qt::UserRole,number);
        }
        if (!active && !result.value("saved").toString().isEmpty())
            list->addItem(result.value("saved").toString());
        if (!list->count()) {
            auto *empty = new QListWidgetItem("No numbered rules.", list);
            empty->setFlags(Qt::NoItemFlags);
        }
        QString note = result.value("message").toString();
        if (note.isEmpty()) note = active ? "Rules are evaluated in order. Select a numbered rule to remove it." :
                                          "Saved rules take effect when the firewall is enabled.";
        feedback->setText(note.left(450));
        controls(false);
        return true;
    }
    bool test() {
        if (load("invalid") || toggle->isEnabled()) return false;
        if (!load(R"({"active":false,"rules":[],"saved":"No saved rules"})") || remove->isEnabled()) return false;
        if (!load(R"({"active":true,"rules":[{"number":1,"text":"443/tcp ALLOW IN Anywhere"}]})")) return false;
        list->setCurrentRow(0);
        return active && remove->isEnabled() && list->currentItem()->data(Qt::UserRole).toInt()==1;
    }
};
}

int main(int argc, char **argv) {
    QApplication app(argc,argv);
    app.setDesktopFileName("flamewall-manager");
    Manager window;
    window.show();
    if (app.arguments().contains("--smoke-test"))
        QTimer::singleShot(50,&app,[&]{app.exit(window.test()?0:1);});
    return app.exec();
}

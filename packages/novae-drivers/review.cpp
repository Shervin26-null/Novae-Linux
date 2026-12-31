// SPDX-License-Identifier: GPL-3.0-or-later
#include "review.hpp"
#include <QLabel>
#include <QLineEdit>
#include <QPlainTextEdit>
#include <QProcess>
#include <QPushButton>
#include <QRegularExpressionValidator>
#include <QScrollBar>
#include <QVBoxLayout>

namespace novae {
// pacman emits an unterminated prompt. Keep partial chunks until its final
// space arrives. The helper pins LC_ALL so the grammar does not depend on KDE.
Prompt parsePrompt(const QString &lastLine) {
    const auto text = lastLine.trimmed();
    if (text.endsWith("[Y/n]", Qt::CaseInsensitive)) return Prompt::Confirm;
    if (text.startsWith("Enter ") && text.endsWith(':')) return Prompt::Number;
    return Prompt::None;
}

Review::Review(const QStringList &ids, QWidget *parent)
    : QDialog(parent), names(ids), process(new QProcess(this)) {
    setWindowTitle("Review installation");
    setMinimumSize(540, 410);
    resize(690, 530);
    auto *box = new QVBoxLayout(this);
    box->setContentsMargins(22, 20, 22, 20);
    box->setSpacing(14);
    status = new QLabel(QString("Install %1 %2").arg(ids.size()).arg(ids.size() == 1 ? "package" : "packages"));
    status->setObjectName("reviewTitle");
    status->setWordWrap(true);
    box->addWidget(status);
    auto *note = new QLabel("This updates the entire system and installs missing dependencies. "
        "Connect to the internet. After authentication, review the transaction below before "
        "confirming. Reboot after driver changes. Live session changes are temporary.");
    note->setWordWrap(true);
    note->setObjectName("hint");
    box->addWidget(note);
    log = new QPlainTextEdit;
    log->setReadOnly(true);
    log->setMaximumBlockCount(10000);
    log->setPlainText("Requested packages\n\n" + ids.join('\n') +
                       "\n\nSystem command\npacman -Syu --needed -- " + ids.join(' '));
    box->addWidget(log, 1);
    auto *bar = new QHBoxLayout;
    box->addLayout(bar);
    auto add = [&](const QString &text, const QString &name) {
        auto *b = new QPushButton(text);
        b->setObjectName(name);
        b->setAutoDefault(false);
        bar->addWidget(b);
        return b;
    };
    cancel = add("Cancel", "closeReview");
    bar->addStretch();
    authorize = add("Authenticate…", "primary");
    yes = add("Yes", "primary");
    no = add("No", "decline");
    number = new QLineEdit;
    number->setPlaceholderText("Number or default");
    number->setAccessibleName("Package choice");
    number->setValidator(new QRegularExpressionValidator(QRegularExpression("[0-9 ,^-]*"), number));
    bar->addWidget(number);
    submit = add("Submit", "primary");
    yes->hide(); no->hide(); number->hide(); submit->hide();
    connect(cancel, &QPushButton::clicked, this, &Review::reject);
    connect(authorize, &QPushButton::clicked, this, &Review::start);
    connect(yes, &QPushButton::clicked, this, [this]{ reply("y"); });
    connect(no, &QPushButton::clicked, this, [this]{ reply("n"); });
    connect(submit, &QPushButton::clicked, this, [this]{ reply(number->text()); });
    connect(number, &QLineEdit::returnPressed, submit, &QPushButton::click);
    process->setProcessChannelMode(QProcess::MergedChannels);
    connect(process, &QProcess::readyReadStandardOutput, this, &Review::receive);
    connect(process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error){
        if (error == QProcess::FailedToStart)
            finish("Could not start pkexec. Check the polkit installation.");
    });
    connect(process, &QProcess::finished, this, [this](int code, QProcess::ExitStatus exit){
        receive();
        if (exit != QProcess::NormalExit) finish("Installation interrupted. Check the package log.");
        else if (code == 0) finish("Packages installed. Reboot and scan again.");
        else if (code == 126) finish("Authentication cancelled");
        else if (code == 127) finish("Authorization failed. Check your desktop’s polkit agent.");
        else finish(QString("Transaction cancelled or failed (exit %1)").arg(code));
    });
}

void Review::reject() {
    // Closing a QProcess mid-transaction can leave the package database locked.
    if (!running) QDialog::reject();
}

void Review::start() {
    if (started || names.isEmpty()) return;
    started = running = true;
    cancel->hide();
    authorize->hide();
    log->clear();
    status->setText("Waiting for authorization or package updates…");
    process->start("/usr/bin/pkexec", QStringList{"--disable-internal-agent", helperPath} + names);
}

void Review::receive() {
    const auto chunk = QString::fromUtf8(process->readAllStandardOutput());
    if (chunk.isEmpty()) return;
    log->moveCursor(QTextCursor::End);
    log->insertPlainText(chunk);
    log->verticalScrollBar()->setValue(log->verticalScrollBar()->maximum());
    lastLine = (lastLine + chunk).section('\n', -1).right(4096);
    const auto prompt = parsePrompt(lastLine);
    const bool confirm = prompt == Prompt::Confirm;
    const bool choose = prompt == Prompt::Number;
    yes->setVisible(confirm); no->setVisible(confirm);
    number->setVisible(choose); submit->setVisible(choose);
    if (confirm) {
        status->setText("Review the question below");
        no->setFocus();
    } else if (choose) {
        status->setText("Choose a package or accept the default");
        number->setFocus();
    } else status->setText("Working… Keep this window open.");
}

void Review::reply(const QString &answer) {
    if (!running || parsePrompt(lastLine) == Prompt::None) return;
    lastLine.clear();
    yes->hide(); no->hide(); number->hide(); submit->hide();
    process->write(answer.toUtf8() + '\n');
    number->clear();
    status->setText("Working… Keep this window open.");
}

void Review::finish(const QString &message) {
    running = false;
    status->setText(message);
    yes->hide(); no->hide(); number->hide(); submit->hide();
    cancel->setText("Close");
    cancel->show();
    cancel->setFocus();
}
}

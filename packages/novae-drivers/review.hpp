// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "plan.hpp"
#include <QDialog>
#include <QHash>
#include <QSet>
#include <QWidget>
#include <vector>

class QLabel;
class QLineEdit;
class QGridLayout;
class QPlainTextEdit;
class QProcess;
class QPushButton;
class QScrollArea;
class QVBoxLayout;

namespace novae {
enum class Prompt { None, Confirm, Number };
Prompt parsePrompt(const QString &lastLine);

class Review final : public QDialog {
public:
    Review(const QStringList &names, QWidget *parent);
    bool started = false;
    void reject() override;
private:
    void start();
    void receive();
    void reply(const QString &answer);
    void finish(const QString &message);
    const QStringList names;
    QProcess *process;
    QPlainTextEdit *log;
    QLabel *status;
    QPushButton *cancel, *authorize, *yes, *no, *submit;
    QLineEdit *number;
    QString lastLine;
    bool running = false;
};

}

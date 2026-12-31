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
inline QString str(string_view text) { return QString::fromUtf8(text.data(), text.size()); }
using Inventory = QHash<QString, QString>;
Inventory readInventory(const QByteArray &output);
enum class Prompt { None, Confirm, Number };
Prompt parsePrompt(const QString &lastLine);
QStringList kitIds(const Kit &kit);
void styleApplication(bool dark);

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

class Store final : public QWidget {
public:
    explicit Store(const QString &iconPath = QStringLiteral("/usr/share/icons/hicolor/scalable/apps/novae-devtools.svg"));
    void refresh();
    void showInventory(Inventory packages, const QString &error = {});
    int count() const { return results; }
    qsizetype selectedCount() const { return selected.size(); }
    bool ready() const { return loaded; }
protected:
    bool eventFilter(QObject *watched, QEvent *event) override;
private:
    struct Card {
        QString id, category, searchable;
        QWidget *body;
        QLabel *status;
        QPushButton *button;
    };
    void buildCard(const Tool &tool, size_t index);
    void populate(bool scrollToTop = false);
    void review();
    void choose(int index);
    void updateCard(const Card &card);
    void updateSelection();
    void updateKits();
    QScrollArea *area;
    QGridLayout *grid;
    QLineEdit *search;
    QWidget *kitPanel, *empty;
    QLabel *title, *summary, *selection, *notice, *emptyMessage;
    QPushButton *reload, *install, *clear;
    std::vector<QPushButton *> tabs, kitsButtons;
    std::vector<Card> cards;
    Inventory installed;
    QSet<QString> selected;
    int page = 0, columns = 0, results = 0;
    bool loaded = false, busy = false;
};
}

// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QMainWindow>
#include <QString>
#include <QVector>

class QLabel;
class QStackedWidget;
class QPushButton;

namespace novae {
struct SystemFacts {
    QString version;
    QString hostname;
    QString kernel;
    QString desktop;
    QString architecture;
    static SystemFacts read();
};

class Welcome final : public QMainWindow {
public:
    explicit Welcome(QWidget *parent = nullptr);
    int pageCount() const;
    QString pageTitle(int index) const;
    bool smokeReady() const;
private:
    QWidget *makeHome();
    QWidget *makeSystem();
    QWidget *makeUpdates();
    QWidget *makeHelp();
    QWidget *makeCard(const QString &eyebrow, const QString &title,
                      const QString &body, const QString &action,
                      const QString &target, bool primary = false);
    void navigate(int index);
    void launch(const QString &target);
    void refreshUpdates();
    void updateStatus(const QString &message, bool good = false);
    QStackedWidget *pages{};
    QVector<QPushButton *> navigation;
    QLabel *status{};
    QLabel *updateSummary{};
    QString updateOutput;
    bool updateFinished = false;
};
}

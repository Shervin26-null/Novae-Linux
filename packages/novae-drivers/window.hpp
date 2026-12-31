// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "scan.hpp"
#include <QWidget>
#include <array>
class QPushButton;
class QLabel;
class QLineEdit;
class QVBoxLayout;
class QScrollArea;

namespace novae {
class Window final : public QWidget {
public:
    explicit Window(bool night, const QString &logo);
    void refresh();
    void showResults(Scan scan);
    qsizetype selectedCount() const { return selected.size(); }
    int currentGroup() const { return group; }
private:
    void display(bool top = false);
    void updateCart();
    Scan data;
    QSet<QString> selected;
    std::array<QPushButton*,3> tabs;
    std::array<QString,3> inks;
    int group=0;
    bool busy=false;
    QLabel *subtitle,*caption,*count,*notice;
    QPushButton *reload,*clear,*install;
    QLineEdit *search;
    QScrollArea *area;
    QVBoxLayout *rows;
};
}

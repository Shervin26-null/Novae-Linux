// SPDX-License-Identifier: GPL-3.0-or-later
#include "store.hpp"
#include <QApplication>
#include <QPalette>

namespace novae {
void styleApplication(bool dark) {
    auto pal = qApp->palette();
    pal.setColor(QPalette::Window, QColor(dark ? "#11111a" : "#f7f7fc"));
    pal.setColor(QPalette::WindowText, QColor(dark ? "#f5f3fc" : "#201a35"));
    pal.setColor(QPalette::Base, QColor(dark ? "#1c1c2a" : "#ffffff"));
    pal.setColor(QPalette::PlaceholderText, QColor(dark ? "#aaa8c1" : "#726d81"));
    pal.setColor(QPalette::Text, pal.color(QPalette::WindowText));
    pal.setColor(QPalette::Highlight, QColor("#7142d5"));
    pal.setColor(QPalette::HighlightedText, Qt::white);
    qApp->setPalette(pal);
    QString sheet = R"(
        QWidget { color: @ink; font-size: 13px; }
        QWidget#store, QDialog { background: @bg; }
        QLabel, QScrollArea, QWidget#list, QWidget#viewport { background: transparent; border: 0; }
        QWidget#rail { background: @rail; border-right: 1px solid @edge; }
        QWidget#footer { background: @rail; border-top: 1px solid @edge; }
        QLabel#brand { font-size: 18px; font-weight: 750; }
        QLabel#wordmark, QLabel#legend {
            font-size: 11px; font-weight: 700; letter-spacing: 1.6px; color: @accent;
        }
        QLabel#legend { color: @muted; padding: 6px 12px; }
        QLabel#heading { font-size: 28px; font-weight: 750; }
        QLabel#reviewTitle { font-size: 19px; font-weight: 700; }
        QLabel#hint, QLabel#desc { color: @muted; }
        QLabel#notice { color: @accent; font-weight: bold; }
        QLabel#name { font-size: 16px; font-weight: 650; }
        QLabel#package { font-family: monospace; font-size: 12px; color: @muted; }
        QLabel#category { color: @muted; font-size: 12px; }
        QLabel#selection { font-weight: 600; }
        QFrame#card { background: @surface; border: 1px solid @edge; border-radius: 14px; }
        QFrame#card[chosen=true] { border-color: @accent; background: @tint; }
        QPushButton, QLineEdit, QPlainTextEdit {
            background: @surface; border: 1px solid @edge; border-radius: 8px; padding: 8px 13px;
        }
        QLineEdit { padding: 10px 12px; selection-background-color: #7142d5; }
        QPlainTextEdit { font-family: monospace; padding: 10px; }
        QPushButton { font-weight: 600; }
        QPushButton:hover, QPushButton#kit:hover { background: @tint; border-color: @accent; }
        QPushButton#primary {
            color: #ffffff; background: #7242d6; border-color: #9266ec;
            padding: 9px 18px; font-weight: bold;
        }
        QPushButton#primary:hover { background: #8654ea; }
        QPushButton#primary:disabled { background: @edge; color: @muted; border-color: @edge; }
        QPushButton#kit { color: @accent; padding: 6px 10px; font-size: 12px; }
        QPushButton#kit:disabled { color: @muted; }
        QPushButton#add { color: @accent; padding: 6px 12px; background: @tint; border: 1px solid @tint; }
        QPushButton#add:hover { border-color: @accent; }
        QPushButton#add:checked { color: white; background: #7242d6; border-color: #9266ec; }
        QPushButton#add:disabled { color: @green; background: transparent; border: 1px solid transparent; }
        QPushButton#nav, QPushButton#clear {
            background: transparent; border: 1px solid transparent; text-align: left;
            padding: 9px 12px; font-weight: 500; color: @muted;
        }
        QPushButton#nav:hover, QPushButton#clear:hover { color: @ink; background: @surface; }
        QPushButton#nav:checked { background: @tint; color: @accent; font-weight: bold; }
        QPushButton:focus, QPushButton#nav:focus, QPushButton#add:focus,
        QPushButton#primary:focus, QPushButton#clear:focus, QLineEdit:focus { border-color: @focus; }
        QScrollBar:vertical { width: 7px; background: transparent; }
        QScrollBar::handle:vertical { background: @edge; min-height: 36px; border-radius: 3px; }
        QScrollBar::handle:vertical:hover { background: @muted; }
        QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical { height: 0px; }
        QScrollBar::add-page:vertical, QScrollBar::sub-page:vertical { background: transparent; }
    )";
    sheet.replace("@bg", pal.color(QPalette::Window).name())
         .replace("@ink", pal.color(QPalette::WindowText).name())
         .replace("@rail", dark ? "#171721" : "#f0eff7")
         .replace("@muted", dark ? "#b0aec6" : "#5c576d")
         .replace("@edge", dark ? "#333241" : "#dcd9e9")
         .replace("@accent", dark ? "#c4a4ff" : "#6131bc")
         .replace("@focus", dark ? "#ffffff" : "#351078")
         .replace("@surface", dark ? "#1e1e2b" : "#ffffff")
         .replace("@tint", dark ? "#33264f" : "#eee6fe")
         .replace("@green", dark ? "#77dfb6" : "#16734d");
    qApp->setStyleSheet(sheet);
}
}

// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QList>
#include <QSet>
#include <QStringList>

namespace novae {
enum Group { Mandatory, Optional, Unneeded };
struct Item {
    Group group;
    QString type, name, reason;
    QStringList packages;
};
struct Scan {
    QList<Item> items;
    QString error;
    bool live = false;
    bool noBus = false;
    int devices = 0;
};
struct Host {
    QString root;  // A test fixture can provide its own sysfs tree.
    QSet<QString> installed;
    QString kernel;
    QString firmwareLog;
};
Scan inspect(const Host &host);
Scan scanHost();
}

// SPDX-License-Identifier: GPL-3.0-or-later
#include "desktop.hpp"
#include "scan.hpp"
#include "review.hpp"
#include "window.hpp"
#include <QApplication>
#include <QDir>
#include <QFile>
#include <QLineEdit>
#include <QProcess>
#include <QPushButton>
#include <QTemporaryDir>
#include <QTimer>
#include <iostream>

using namespace novae;
#define CHECK(test) do { if (!(test)) {std::cerr<<"Test failed at line "<<__LINE__<<"  "<<#test<<"\n";std::exit(1);} } while (false)

struct Fixture {
    QTemporaryDir tmp;
    Host h{tmp.path(),{},"7.4.0-novae-1",{}};
    void put(QString path,QString value) {
        QFile f(h.root+path);
        CHECK(QDir().mkpath(QFileInfo(f).path()));
        CHECK(f.open(QIODevice::WriteOnly));
        f.write(value.toUtf8());
    }
    void pci(QString slot,QString id,QString cls,QString driver={}) {
        auto path="/sys/bus/pci/devices/"+slot+"/";
        put(path+"class","0x"+cls+"00");
        put(path+"vendor","0x"+id.left(4));
        put(path+"device","0x"+id.right(4));
        if (!driver.isEmpty()) {
            auto d=h.root+"/sys/bus/pci/drivers/"+driver;
            CHECK(QDir().mkpath(d));
            CHECK(QFile::link(d,h.root+path+"driver"));
        }
    }
    void usb(QString node,QString id) {
        auto base="/sys/bus/usb/devices/"+node+"/";
        put(base+"idVendor",id.left(4)); put(base+"idProduct",id.right(4));
    }
    void headers(){
        h.installed.insert("linux-novae-headers");
        put("/usr/lib/modules/"+h.kernel+"/build/Makefile","all:");
    }
    bool offers(QString pkg, Group group) {
        const auto scan=inspect(h);
        CHECK(scan.error.isEmpty());
        return std::ranges::any_of(scan.items,[&](const Item &i){return i.group==group && i.packages.contains(pkg);});
    }
};

int main(int argc,char **argv) {
    QApplication app(argc,argv);
    const auto setDesktop = [](const char *name, const char *value) { qputenv(name, value); };
    qunsetenv("XDG_SESSION_DESKTOP"); qunsetenv("DESKTOP_SESSION");
    setDesktop("XDG_CURRENT_DESKTOP", "KDE"); CHECK(desktopKind() == "plasma");
    setDesktop("XDG_CURRENT_DESKTOP", "GNOME"); CHECK(desktopKind() == "gnome");
    setDesktop("XDG_CURRENT_DESKTOP", "COSMIC"); CHECK(desktopKind() == "cosmic");
    setDesktop("XDG_CURRENT_DESKTOP", "XFCE"); CHECK(desktopKind() == "xfce");
    setDesktop("XDG_CURRENT_DESKTOP", "openbox"); CHECK(desktopKind() == "openbox");
    setDesktop("XDG_CURRENT_DESKTOP", "sway"); CHECK(desktopKind() == "sway");
    setDesktop("NOVAE_COLOR_SCHEME", "dark"); CHECK(darkPalette(app.palette()));
    setDesktop("NOVAE_COLOR_SCHEME", "light"); CHECK(!darkPalette(app.palette()));
    qunsetenv("NOVAE_COLOR_SCHEME"); qunsetenv("XDG_CURRENT_DESKTOP");

    for (const auto &t:catalog) CHECK(findTool(t.id)==&t);
    CHECK(transaction({}).empty());
    for (auto arg:{"--config","--noconfirm","gcc","/tmp/x","mesa;id","mesa"}) {
        string_view bad[]{"mesa",arg};
        CHECK(transaction(bad).empty());
        CHECK(QProcess::execute("./install-helper",{"mesa",arg})==64);
    }
    string_view ok[]{"openrgb","brightnessctl"};
    CHECK((transaction(ok)==Arguments{managerPath,"-Syu","--needed","--color","never","--noprogressbar","--","openrgb","brightnessctl"}));
    CHECK(parsePrompt("Proceed with installation? [Y/n] ")==Prompt::Confirm);
    CHECK(parsePrompt("Enter a number (default=1): ")==Prompt::Number);
    Fixture bt;
    bt.usb("1-2","8087:0026");
    bt.put("/sys/bus/usb/devices/1-2:1.0/bInterfaceClass","e0");
    bt.put("/sys/bus/usb/devices/1-2:1.0/bInterfaceSubClass","01");
    bt.put("/sys/bus/usb/devices/1-2:1.0/bInterfaceProtocol","01");
    for (auto desktop : {"GNOME","COSMIC","XFCE","openbox","sway"}) {
        setDesktop("XDG_CURRENT_DESKTOP",desktop);
        CHECK(bt.offers("bluez",Optional) && !bt.offers("bluedevil",Optional));
    }
    setDesktop("XDG_CURRENT_DESKTOP","KDE");
    CHECK(bt.offers("bluedevil",Optional));
    qunsetenv("XDG_CURRENT_DESKTOP");
    Fixture legacy;
    legacy.headers();legacy.pci("00","10de:1b80","0300");
    CHECK(!legacy.offers("nvidia-open-dkms",Mandatory));
    Fixture nv;
    nv.pci("01","10de:2684","0300");
    CHECK(!nv.offers("nvidia-open-dkms",Mandatory));
    nv.headers();CHECK(nv.offers("nvidia-open-dkms",Mandatory));
    nv.h.installed.insert("nvidia-dkms");CHECK(!nv.offers("nvidia-open-dkms",Mandatory));
    nv.h.installed.remove("nvidia-dkms");
    nv.put("/run/archiso/bootmnt/novae/x86_64/airootfs.sfs","live");
    CHECK(!nv.offers("nvidia-open-dkms",Mandatory));
    Fixture a;
    a.pci("01","1002:73bf","0300","amdgpu");
    CHECK(a.offers("vulkan-radeon",Optional) && a.offers("mesa",Mandatory));
    a.h.installed.insert("mesa");
    CHECK(!a.offers("mesa",Mandatory));
    a.pci("02","10ec:8168","0200");
    CHECK(a.offers("linux-firmware-realtek",Optional));
    a.h.firmwareLog="Direct firmware load for rtl_nic/rtl8168h-2.fw failed with error -2";
    CHECK(a.offers("linux-firmware-realtek",Mandatory));
    Fixture adapter;
    adapter.usb("2-1","0bda:8153");
    CHECK(adapter.offers("linux-firmware-realtek",Optional));
    CHECK(inspect(adapter.h).items.first().type=="Ethernet");
    Fixture f;
    CHECK(inspect(f.h).noBus);
    f.headers();
    f.h.installed.unite({"mesa","linux-firmware-intel","linux-firmware-nvidia","intel-ucode","vulkan-intel"});
    f.pci("01","10de:2684","0300","nouveau");
    f.pci("02","8086:46a6","0300","i915");
    f.pci("03","8086:15f3","0200","igc");
    f.pci("04","8086:51a3","0c05","i801_smbus");
    f.pci("05","1002:73bf","0300","vfio-pci");
    f.usb("1-1","2516:0051");f.put("/sys/bus/usb/devices/1-1/product","AMD Wraith Prism");
    f.put("/sys/class/leds/asus::kbd_backlight/brightness","1");
    f.put("/sys/class/backlight/intel_backlight/brightness","12");
    CHECK(f.offers("openrgb",Optional) && f.offers("brightnessctl",Optional));
    CHECK(f.offers("nvidia-open-dkms",Optional));
    CHECK(!f.offers("vulkan-radeon",Optional) && !f.offers("vulkan-intel",Optional));
    auto scan=inspect(f.h);
    CHECK(std::ranges::count_if(scan.items,[](const Item &i){return i.packages.contains("openrgb");})==2);
    CHECK(std::ranges::any_of(scan.items,[](const Item &i){return i.group==Unneeded && i.reason.contains("igc");}));
    for (bool dark:{true,false}) {
        Window w(dark,"novae-drivers.svg");
        w.showResults(scan);w.show();app.processEvents();
        CHECK(!w.windowIcon().isNull() && w.currentGroup()==Optional && w.selectedCount()==0);
        auto select=[&](QString pkg) {
            for (auto *b:w.findChildren<QPushButton*>("choose")) {
                if (b->isVisibleTo(&w) && b->property("packages").toStringList().contains(pkg)) {
                    b->click();app.processEvents();return;
                }
            }
            CHECK(false);
        };
        select("openrgb");CHECK(w.selectedCount()==1);
        auto *install=w.findChild<QPushButton*>("primary");
        CHECK(install && install->isEnabled());
        if (app.arguments().contains("--capture")) CHECK(w.grab().save(dark?"drivers.png":"drivers-light.png"));
        QTimer::singleShot(0,[]{
            auto *d=dynamic_cast<Review*>(QApplication::activeModalWidget());
            CHECK(d && !d->started);d->reject();
        });
        install->click();CHECK(w.selectedCount()==1);
        w.findChild<QLineEdit*>("search")->setText("keyboard");
        app.processEvents();select("brightnessctl");CHECK(w.selectedCount()==2);
        w.findChild<QPushButton*>("clear")->click();
        CHECK(!install->isEnabled());
        w.resize(740,540);
        w.showResults(inspect(a.h));app.processEvents();
        CHECK(w.currentGroup()==Mandatory && !w.grab().isNull());
        w.showResults(scan);
        for (auto *b:w.findChildren<QPushButton*>("tab")) b->click();
        CHECK(w.currentGroup()==Unneeded);
    }
    std::cout<<"PASS  Hardware classification, safe NVIDIA eligibility, firmware, USB lighting, selection and cancellation\n";
}

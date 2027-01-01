// SPDX-License-Identifier: GPL-3.0-or-later
#include "scan.hpp"
#include "desktop.hpp"
#include "catalog.hpp"
#include "hardware.hpp"
#include <QDir>
#include <QFile>
#include <QHash>
#include <QProcess>
#include <QRegularExpression>
#include <QSysInfo>
#include <algorithm>

namespace novae {
namespace {
QString read(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return {};
    return QString::fromUtf8(f.read(65536)).trimmed();
}
QStringList dirs(const QString &path) {
    return QDir(path).entryList(QDir::Dirs | QDir::NoDotAndDotDot,QDir::Name);
}
QString hex(const QString &path) {
    auto t=read(path).toLower();
    return t.startsWith("0x") ? t.mid(2) : t;
}
QString driver(const QString &path) {
    return QFileInfo(QFileInfo(path+"/driver").symLinkTarget()).fileName();
}
bool command(const QString &path, const QStringList &args, QString &output) {
    QProcess p;
    p.start(path,args);
    if (!p.waitForStarted(2000) || !p.waitForFinished(12000) ||
        p.exitStatus()!=QProcess::NormalExit || p.exitCode()!=0) return false;
    output=QString::fromUtf8(p.readAllStandardOutput()).trimmed();
    return true;
}
bool contains(const char *table,const QString &id) {
    return !id.isEmpty() && QByteArrayView(table).contains(("\n"+id+"\n").toLatin1());
}
QString pciName(const QString &root,const QString &id) {
    QFile f(root+"/usr/share/hwdata/pci.ids");
    if (!f.open(QIODevice::ReadOnly)) return {};
    bool found=false;
    const auto vendor = id.left(4).toLatin1()+"  ";
    const auto device = "\t"+id.right(4).toLatin1()+"  ";
    while (!f.atEnd()) {
        auto line=f.readLine();
        if (line.startsWith('#') || line.trimmed().isEmpty()) continue;
        if (!found) { found=line.startsWith(vendor); continue; }
        if (!line.startsWith('\t')) break;
        if (line.startsWith(device)) return QString::fromUtf8(line.mid(device.size())).trimmed();
    }
    return {};
}
const QHash<QString,QString> firmware = {
    {"8086","intel"},{"10ec","realtek"},{"0bda","realtek"},{"14e4","broadcom"},
    {"168c","atheros"},{"1969","atheros"},{"17cb","atheros"},{"14c3","mediatek"},
    {"0e8d","mediatek"},{"11ab","marvell"},{"1077","qlogic"},{"15b3","mellanox"},
    {"19ee","nfp"},{"0cf3","atheros"},{"0a5c","broadcom"},{"8087","intel"}
};
}

Scan inspect(const Host &host) {
    Scan s;
    const auto &r=host.root;
    const auto &pkgs=host.installed;
    const QString sys=r+"/sys";
    auto exists=[&](const QString &file){return QFileInfo::exists(r+file);};
    s.live=exists("/run/archiso/bootmnt/novae/x86_64/airootfs.sfs");
    auto item=[&](Group group,QString type,QString name,QString reason,QStringList wanted=QStringList{}) {
        QStringList missing;
        for (const auto &pkg:wanted) {
            if (!findTool(pkg.toStdString())) {s.error="Invalid hardware package rule.";return;}
            if (!pkgs.contains(pkg)) missing.append(pkg);
        }
        if (!wanted.isEmpty() && missing.isEmpty()) {
            group=Unneeded;
            reason="Installed  ·  "+wanted.join(", ");
        }
        s.items.append(Item{group,type,name,reason,missing});
    };
    auto bound=[&](QString type,QString name,QString module) {
        item(Unneeded,type,name,"Active kernel driver  ·  "+module);
    };
    auto hint=[&](const QString &path) {
        const auto alias=read(path+"/modalias");
        QString modules;
        if (r.isEmpty() && !alias.isEmpty() && !alias.startsWith('-') &&
            command("/usr/bin/modprobe",{"--resolve-alias",alias},modules) && !modules.isEmpty())
            return QString("No bound driver. Kernel candidates: ")+modules.split('\n').join(", ")+". Check the boot log.";
        return QString("No bound driver. Check the kernel log and device ID before installing anything.");
    };
    auto missingFile=[&](const QString &vendor) {
        static const QHash<QString,QStringList> prefixes={
            {"realtek",{"rtl_nic/","rtlwifi/","rtw88/","rtw89/","rtl_bt/"}},
            {"intel",{"iwlwifi-","intel/iwlwifi-","intel/ice/","intel/ibt-"}},
            {"broadcom",{"brcm/","bnx2/","bnx2x/"}},{"atheros",{"ath10k/","ath11k/","ath12k/"}},
            {"mediatek",{"mediatek/"}},{"qlogic",{"qed/","ql2"}},{"marvell",{"mrvl/"}},
            {"amdgpu",{"amdgpu/"}},{"radeon",{"radeon/"}}
        };
        static const QRegularExpression failed("firmware load for ([A-Za-z0-9._/-]+) failed with error -2",
                                                QRegularExpression::CaseInsensitiveOption);
        auto it=failed.globalMatch(host.firmwareLog);
        while (it.hasNext()) {
            const auto file=it.next().captured(1);
            for (const auto &prefix:prefixes.value(vendor))
                if (file.startsWith(prefix)) return file;
        }
        return QString{};
    };
    auto network=[&](QString type,QString id,QString name,QString module,QString path) {
        if (!module.isEmpty()) bound(type,name,module);
        else item(Mandatory,type,name,hint(path));
        QString vendor=firmware.value(id.left(4));
        if (vendor.isEmpty()) return;
        const QString pkg="linux-firmware-"+vendor;
        // A vendor match is an option, never proof that the blob is required.
        const auto missing=missingFile(vendor);
        if (!missing.isEmpty() && module.isEmpty() && !pkgs.contains(pkg))
            item(Mandatory,type,name+" firmware","Unbound controller. The kernel reported missing "+missing+".",{pkg});
        else if (!pkgs.contains(pkg))
            item(Optional,type,name+" firmware","Matching vendor firmware. May help if the kernel reports missing files.",{pkg});
    };
    const QString pci=sys+"/bus/pci/devices",usb=sys+"/bus/usb/devices";
    s.noBus=!QFileInfo(pci).isReadable() && !QFileInfo(usb).isReadable();
    bool smbus=false;
    bool unsupportedNv=false;
    const auto pciDevices=dirs(pci);
    auto supportsOpen=[&](const QString &path){
        QString id=hex(path+"/device");
        return contains(nvIds,id) || contains(nvIds,id+":"+hex(path+"/subsystem_vendor")+":"+hex(path+"/subsystem_device"));
    };
    // A single NVIDIA module serves every GPU, so do not switch a mixed legacy system.
    for (const auto &slot:pciDevices) {
        auto path=pci+"/"+slot;
        if (hex(path+"/vendor")=="10de" && hex(path+"/class").startsWith("03") &&
            driver(path)!="vfio-pci" && !supportsOpen(path)) unsupportedNv=true;
    }
    for (const auto &slot:pciDevices) {
        const auto path=pci+"/"+slot, cls=hex(path+"/class").left(4);
        const auto vendor=hex(path+"/vendor"),id=vendor+":"+hex(path+"/device");
        const auto module=driver(path);
        if (cls=="0c05") smbus=true;
        const bool gpu=cls.startsWith("03"),net=cls.startsWith("02"),audio=cls=="0403"||cls=="0401"||cls=="0400";
        if (!gpu && !net && !audio) continue;
        ++s.devices;
        QString name=pciName(r,id);
        QString type=gpu?"Graphics":net?(cls=="0200"?"Ethernet":cls=="0280"?"Wireless":"Network"):"Audio";
        if (name.isEmpty()) {
            static const QHash<QString,QString> brands={{"8086","Intel"},{"10de","NVIDIA"},{"1002","AMD Radeon"},
                {"10ec","Realtek"},{"14e4","Broadcom"},{"168c","Atheros"},{"14c3","MediaTek"}};
            name=brands.value(vendor,"PCI")+" "+type;
        }
        name+="  ·  "+id;
        if (module=="vfio-pci" || module=="pci-stub") {bound(type,name,module);continue;}
        if (net) {network(type,id,name,module,path);continue;}
        if (audio) {
            if (!module.isEmpty()) bound(type,name,module);
            else item(Mandatory,type,name,hint(path));
            if (module.contains("sof") || (module.isEmpty() && vendor=="8086"))
                item(Optional,type,"Sound Open Firmware","DSP firmware for compatible audio controllers.",{"sof-firmware"});
            if (vendor=="1013") item(Optional,type,"Cirrus audio","Cirrus device firmware.",{"linux-firmware-cirrus"});
            continue;
        }
        const bool unbound=module.isEmpty();
        if (!unbound) bound(type,name,module);
        else item(Mandatory,type,name,hint(path));
        if (vendor=="10de") {
            if (module=="nvidia" || module=="nvidia-drm") {
                item(Mandatory,type,"NVIDIA userspace","Libraries for the active NVIDIA kernel driver.",{"nvidia-utils"});
                continue;
            }
            if (module=="nouveau" || unbound)
                item(Optional,type,"NVIDIA firmware","Device firmware for the open graphics stack.",{"linux-firmware-nvidia"});
            if (module=="nouveau") item(Mandatory,type,"Mesa graphics","3D acceleration for Nouveau.",{"mesa"});
            if (!unbound && module!="nouveau") continue;
            const auto group=unbound?Mandatory:Optional;
            QString blocked;
            if (unsupportedNv) blocked="This GPU or another installed NVIDIA GPU is outside the supported PCI list.";
            else if (!pkgs.contains("linux-novae-headers") || !exists("/usr/lib/modules/"+host.kernel+"/build/Makefile"))
                blocked="Matching Novae kernel headers are missing. Check the running kernel before using DKMS.";
            else if (s.live) blocked="Install the system and reboot from disk before switching GPU drivers.";
            else if (std::ranges::any_of(pkgs,[](const auto &p){
                return p=="nvidia" || p=="nvidia-open" || p=="nvidia-open-lts" || p=="nvidia-dkms" ||
                       (p.startsWith("nvidia-") && p.endsWith("-dkms") && p!="nvidia-open-dkms");
            })) blocked="Another NVIDIA kernel package is present. Resolve the driver conflict manually.";
            if (!blocked.isEmpty()) {
                item(unbound?Mandatory:Unneeded,type,"NVIDIA DKMS unavailable",blocked);
            } else if (pkgs.contains("nvidia-open-dkms") && pkgs.contains("nvidia-utils")) {
                item(unbound?Mandatory:Unneeded,type,"NVIDIA DKMS installed","Restart and verify the loaded module with dkms status.");
            } else {
                item(group,type,"NVIDIA Open DKMS  ·  "+id,
                     "Supported PCI ID. Replaces Nouveau on reboot. Check Secure Boot and DKMS build results.",
                     {"nvidia-open-dkms","nvidia-utils"});
            }
        } else if (vendor=="1002" || vendor=="8086") {
            const bool amd=vendor=="1002";
            item(Mandatory,type,amd?"AMD Radeon graphics":"Intel graphics","Mesa userspace rendering libraries.",{"mesa"});
            if (amd && module!="radeon" && module!="amdgpu") {
                if (unbound) item(Optional,type,"AMD display firmware","Both Radeon families are included for this unbound device.",
                                  {"linux-firmware-amdgpu","linux-firmware-radeon"});
                continue;
            }
            const auto fw=amd?(module=="radeon"?"linux-firmware-radeon":"linux-firmware-amdgpu"):"linux-firmware-intel";
            const auto missing=amd?missingFile(module):QString{};
            item(missing.isEmpty()?Optional:Mandatory,type,amd?"Radeon firmware":"Intel firmware",
                 missing.isEmpty()?"Vendor firmware for this display controller.":"Kernel reported missing "+missing+".",{fw});
            if (module=="amdgpu" || module=="i915" || module=="xe")
                item(Optional,type,amd?"Radeon Vulkan":"Intel Vulkan","Vulkan support for compatible GPUs.",{amd?"vulkan-radeon":"vulkan-intel"});
        } else if (vendor=="15ad") {
            item(Optional,"Virtual machine","VMware integration","Guest desktop integration.",{"open-vm-tools"});
        } else if (vendor=="80ee") {
            item(Optional,"Virtual machine","VirtualBox integration","Guest desktop utilities.",{"virtualbox-guest-utils"});
        } else if (vendor=="1b36" && id=="1b36:0100") {
            item(Optional,"Virtual machine","SPICE integration","Clipboard and display resizing for SPICE guests.",{"spice-vdagent"});
        }
    }

    QStringList lights;
    const auto usbs=dirs(usb);
    for (const auto &node:usbs) {
        if (node.contains(':') || node.startsWith("usb")) continue;
        const QString path=usb+"/"+node;
        QString id=hex(path+"/idVendor")+":"+hex(path+"/idProduct");
        if (id.size()!=9) continue;
        QString name=read(path+"/product").simplified().left(74);
        if (name.isEmpty()) name="USB device";
        name+="  ·  "+id;
        static const QSet<QString> usbEthernet={"0bda:8152","0bda:8153","0bda:8155","0bda:8156",
            "0bda:8157","0b95:1790","0b95:7720","0b95:772a","0b95:772b"};
        bool bluetooth=false,net=usbEthernet.contains(id),wifi=false;
        QString module,iface=path;
        for (const auto &key:usbs) {
            if (!key.startsWith(node+":")) continue;
            const auto p=usb+"/"+key,mod=driver(p),c=hex(p+"/bInterfaceClass");
            if (mod=="btusb" || (c=="e0" && hex(p+"/bInterfaceSubClass")=="01" && hex(p+"/bInterfaceProtocol")=="01"))
                bluetooth=true;
            const auto nets=dirs(p+"/net");
            const bool wireless=std::ranges::any_of(nets,[](const auto &n){return n.startsWith("wl");});
            const bool eth=(c=="02" && (hex(p+"/bInterfaceSubClass")=="06" || hex(p+"/bInterfaceSubClass")=="0d"));
            if (wireless || eth || !nets.isEmpty() || mod=="r8152" || mod.startsWith("asix") ||
                (usbEthernet.contains(id) && iface==path)) {
                net=true;wifi|=wireless;iface=p;if(!mod.isEmpty())module=mod;
            }
        }
        if (net) {++s.devices;network(wifi?"Wireless":"Ethernet",id,name,module,iface);}
        if (bluetooth) {
            ++s.devices;
            QStringList tools{"bluez", "bluez-utils"};
            const bool plasma = desktopKind() == "plasma";
            if (plasma) tools << "bluedevil";
            item(Optional, "Bluetooth", name, plasma
                 ? "Bluetooth stack, command-line tools and Plasma controls."
                 : "Bluetooth stack and command-line tools.", tools);
        }
        if (contains(rgbIds,id)) {++s.devices;lights<<name;}
    }
    if (!lights.isEmpty()) item(Optional,"Lighting","OpenRGB peripherals",
        "USB matches in OpenRGB device rules. Confirm the model in OpenRGB. "+lights.join(", "),{"openrgb"});
    if (smbus || std::ranges::any_of(dirs(sys+"/bus/i2c/devices"),[&](const auto &dev){return read(sys+"/bus/i2c/devices/"+dev+"/name").contains("SMBus",Qt::CaseInsensitive);}))
        item(Optional,"Lighting","RGB memory and motherboard",
             "SMBus detected. Check your RAM and board for OpenRGB compatibility.",{"openrgb"});
    auto leds=dirs(sys+"/class/leds");
    bool keyboard=std::ranges::any_of(leds,[](const QString &n){return n.contains("kbd_backlight")||n.contains("keyboard_backlight");});
    if (keyboard) {++s.devices;item(Optional,"Lighting","Keyboard backlight",
        "A keyboard LED is exposed by the kernel. Adjust its brightness with brightnessctl.",{"brightnessctl"});}
    if (!dirs(sys+"/class/backlight").isEmpty()) {++s.devices;item(Optional,"Lighting","Laptop display backlight",
        "Adjust the detected display backlight with brightnessctl.",{"brightnessctl"});}
    const auto cpu=read(r+"/proc/cpuinfo");
    if (!cpu.contains("hypervisor") && !s.noBus) {
        if (cpu.contains("GenuineIntel")) item(Optional,"Processor","Intel microcode","CPU stability and security fixes.",{"intel-ucode"});
        if (cpu.contains("AuthenticAMD")) item(Optional,"Processor","AMD microcode","CPU stability and security fixes.",{"amd-ucode"});
    }
    return s;
}

Scan scanHost() {
    Host host;
    host.kernel=QSysInfo::kernelVersion();
    QString list;
    if (!command("/usr/bin/pacman",{"-Qq"},list) || list.isEmpty()) {
        Scan failed;
        failed.error="Cannot read the installed package database. Check pacman and scan again.";
        return failed;
    }
    for (const auto &line:list.split('\n',Qt::SkipEmptyParts)) host.installed.insert(line);
    // Only read firmware errors visible to the current user. Missing log access is normal.
    command("/usr/bin/journalctl",{"--no-pager","-q","-k","-b","-o","cat","-n","256",
            "--grep=firmware load for .* failed with error -2"},host.firmwareLog);
    return inspect(host);
}
}

#!/usr/bin/env bash
set -Eeuo pipefail
# All files here are shared by the live and installed systems. A service
# creates the live user later, only in the temporary writable overlay.
if getent passwd novae >/dev/null; then
    echo 'Refusing to put a live login in the installation source' >&2
    exit 1
fi
passwd -l root
systemctl enable NetworkManager.service sddm.service novae-live-keys.service
systemctl set-default graphical.target
/usr/lib/novae/novae-identity
for file in /etc/os-release /etc/lsb-release; do
    grep -qx 'LOGO=novae-linux' "$file" || { echo "Invalid Novae logo in $file" >&2; exit 1; }
done
for executable in live-user launch prepare-target finish-target; do
    test -x "/usr/local/lib/novae-installer/$executable"
done
test -s /usr/share/icons/hicolor/256x256/apps/novae-linux.png
test -s /usr/share/wayland-sessions/plasma.desktop
test -x /usr/lib/novae-devtools/install
test -x /usr/lib/novae-drivers/install
QT_QPA_PLATFORM=offscreen novae-drivers --smoke-test
test -x /usr/bin/novae-welcome
QT_QPA_PLATFORM=offscreen flamewall-manager --smoke-test
flamewall --version
QT_QPA_PLATFORM=offscreen novae-welcome --smoke-test
QT_QPA_PLATFORM=offscreen novae-devtools --smoke-test
novae-apply-system-config
install -d /etc/calamares
cp -a /usr/share/novae/calamares/etc/. /etc/calamares/
# Keep the ISO build's local file repository out of the installed pacman.conf.
sed -i '/^\[novae-local\]$/,/^$/d' /etc/pacman.conf
if ! grep -q '^Server[[:space:]]*=' /etc/pacman.d/mirrorlist; then
    sed -i -E 's/^#[[:space:]]*(Server[[:space:]]*=)/\1/' /etc/pacman.d/mirrorlist
fi
sed -i 's/^#en_US.UTF-8 UTF-8$/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
# Catch missing libraries or modules in the actual package before compression.
for module in unpackfs packagechooser packages shellprocess initcpiocfg initcpio bootloader grubcfg; do
    test -s "/usr/lib/calamares/modules/$module/module.desc" || {
        echo "Missing Calamares module $module" >&2
        exit 1
    }
done
QT_QPA_PLATFORM=offscreen calamares --version
mapfile -t live_only < /usr/local/lib/novae-installer/live-packages
pacman -R --print --print-format '%n' -- "${live_only[@]}"
# Refresh after selecting the Novae Plymouth theme. The preset also governs
# the first image generated during pacman's kernel transaction.
mkinitcpio -p linux-novae
/usr/local/lib/novae-installer/check-kernel

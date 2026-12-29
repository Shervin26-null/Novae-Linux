#!/usr/bin/env bash
set -Eeuo pipefail
useradd -m -G wheel -s /bin/bash novae
passwd -d novae
systemctl enable NetworkManager.service sddm.service
ln -sfn /etc/novae-release /etc/os-release
ln -sfn /etc/novae-issue /etc/issue
novae-apply-system-config
install -d /etc/calamares
cp -a /usr/share/novae/calamares/etc/. /etc/calamares/
sed -i '/\[novae-local\]/,/^$/d' /etc/pacman.conf

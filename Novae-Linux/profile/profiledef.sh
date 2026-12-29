#!/usr/bin/env bash
iso_name="novae"
iso_label="NOVAE_$(date +%Y%m)"
iso_publisher="Novae Linux <https://github.com/Shervin26-null/Novae-Linux>"
iso_application="Novae Linux Live/Rescue Environment"
iso_version="0.1"
install_dir="novae"
buildmodes=('iso')
bootmodes=('bios.syslinux' 'uefi.grub')
arch="x86_64"
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
)
pacman_conf="pacman.conf"

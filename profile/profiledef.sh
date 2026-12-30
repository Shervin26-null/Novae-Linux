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
airootfs_image_type="squashfs"
airootfs_image_tool_options=(-comp zstd -Xcompression-level 15 -b 1M)
file_permissions=(
  ["/root"]="0:0:750"
  ["/usr/local/lib/novae-installer/check-kernel"]="0:0:755"
  ["/usr/local/lib/novae-installer/live-user"]="0:0:755"
  ["/usr/local/lib/novae-installer/launch"]="0:0:755"
  ["/usr/local/lib/novae-installer/prepare-target"]="0:0:755"
  ["/usr/local/lib/novae-installer/finish-target"]="0:0:755"
)
pacman_conf="pacman.conf"

#!/usr/bin/env bash
# No kernel generation. Exercise the same drop-in under both initramfs backends.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
(
    source profile/airootfs/etc/mkinitcpio.d/linux-novae.preset
    [[ $ALL_kver == /boot/vmlinuz-linux-novae && ${PRESETS[*]} == archiso && $archiso_options == '-S autodetect' &&
       $archiso_image == /boot/initramfs-linux-novae.img ]]
    source "profile/airootfs$archiso_config"
    [[ " ${HOOKS[*]} " == *' archiso '* && " ${HOOKS[*]} " == *' plymouth '* &&
       " ${HOOKS[*]} " != *' autodetect '* ]]
)
base=overlay/usr/local/lib/novae-installer
source "$base/linux-novae.preset"
[[ $ALL_kver == /boot/vmlinuz-linux-novae && ${PRESETS[*]} == default && $default_options == '-S autodetect' &&
   $default_image == /boot/initramfs-linux-novae.img && ! -v default_config && ! -v ALL_config ]]
source "$base/mkinitcpio.conf"
[[ " ${HOOKS[*]} " != *' autodetect '* && " ${HOOKS[*]} " != *' archiso '* ]]
for backend in systemd udev; do
    encryption=encrypt
    if [[ $backend == systemd ]]; then encryption=sd-encrypt; fi
    HOOKS=(base "$backend" autodetect microcode modconf keyboard plymouth block "$encryption" lvm2 resume filesystems fsck)
    for pass in 1 2; do
        source "$base/zz-novae-portable.conf"
        [[ ${HOOKS[*]} == "base $backend plymouth microcode modconf keyboard block $encryption lvm2 resume filesystems fsck" ]]
    done
done
unset HOOKS
HOOKS="base udev keyboard autodetect block encrypt filesystems"
source "$base/zz-novae-portable.conf"
[[ ${HOOKS[*]} == "base udev plymouth keyboard block encrypt filesystems" ]]
echo 'Live and target presets, portable hook filtering and storage-hook preservation passed.'

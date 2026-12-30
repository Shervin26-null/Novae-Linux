#!/usr/bin/env bash
# Keep the bootloader commands ("linux", "linuxefi" etc.) untouched.
set -Eeuo pipefail
grub=${1:?GRUB directory}
bios=${2:?Syslinux directory}
mode=${3:?patch or check}
[[ $mode == patch || $mode == check ]] || exit 2
for dir in "$grub" "$bios"; do
    files=("$dir"/*.cfg)
    [[ -f ${files[0]} ]] || { echo "No boot entries in $dir" >&2; exit 1; }
    if [[ $mode == patch ]]; then
        sed -E -i \
            -e 's/vmlinuz-linux([^[:alnum:]_-]|$)/vmlinuz-linux-novae\1/g' \
            -e 's/initramfs-linux\.img/initramfs-linux-novae.img/g' "${files[@]}"
    fi
    if grep -En 'vmlinuz-linux([^[:alnum:]_-]|$)|initramfs-linux\.img' "${files[@]}"; then
        echo "Stock kernel reference in $dir" >&2
        exit 1
    fi
    for target in vmlinuz-linux-novae initramfs-linux-novae.img; do
        grep -Fq -- "$target" "${files[@]}" || { echo "Missing $target in $dir" >&2; exit 1; }
    done
done

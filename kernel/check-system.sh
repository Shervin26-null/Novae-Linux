#!/usr/bin/env bash
# Executed inside both the assembled ISO root and the installed target.
# The build host or live session may be running a different kernel.
set -Eeuo pipefail
trap 'echo "Novae kernel system check failed on line $LINENO" >&2' ERR
pacman -Q linux-novae linux-novae-headers linux-novae-firmware
kernel=$(pacman -Q linux-novae)
headers=$(pacman -Q linux-novae-headers)
[[ ${kernel#* } == "${headers#* }" ]]
shopt -s nullglob
images=(/usr/lib/modules/*-novae-*/vmlinuz)
(( ${#images[@]} == 1 ))
dir=${images[0]%/*}
release=${dir##*/}
[[ $(<"$dir/pkgbase") == linux-novae && $(<"$dir/build/include/config/kernel.release") == "$release" ]]
cmp "$dir/vmlinuz" /boot/vmlinuz-linux-novae
cmp /usr/share/linux-novae/config "$dir/build/.config"
for module in kvm kvm_intel kvm_amd; do
    vermagic=$(modinfo -k "$release" -F vermagic "$module")
    [[ ${vermagic%% *} == "$release" ]]
done
mapfile -t firmware < /usr/share/linux-novae/firmware-packages
(( ${#firmware[@]} > 0 ))
pacman -Q -- "${firmware[@]}"
for vendor in amdgpu intel-ucode amd-ucode; do
    [[ -n $(find "/usr/lib/firmware/$vendor/" -type f -size +0c -print -quit) ]] ||
        { echo "Missing firmware for $vendor" >&2; exit 1; }
done
echo "Verified Novae $release, both KVM backends, headers and firmware."

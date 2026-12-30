#!/usr/bin/env bash
# Verify actual Archiso outputs inside the Arch Linux Actions container.
set -Eeuo pipefail
iso=${1:?ISO} work=${2:?archiso work directory} log=${3:?mkarchiso log}
fail() { echo "ISO validation: $*" >&2; exit 1; }
media=$work/iso
image=$media/novae/x86_64/airootfs.sfs
initrd=$media/novae/boot/x86_64/initramfs-linux.img
for f in "$iso" "$image" "$initrd" "$media/novae/boot/x86_64/vmlinuz-linux" \
    "$media/boot/grub/grub.cfg" "$media/boot/grub/themes/novae/"{theme.txt,background.png} \
    "$media/EFI/BOOT/BOOTX64.EFI" "$media/boot/syslinux/isolinux.bin" "$log"; do
    [[ -s $f ]] || fail "missing $f"
done
grub-script-check "$media/boot/grub/grub.cfg"
grep -Fq '/boot/grub/themes/novae/theme.txt' "$media/boot/grub/grub.cfg" || fail "missing GRUB theme"
# Check the finished ISO directory records as well as the staging tree.
bsdtar -tf "$iso" >"$work/iso-files"
grep -Eq '^(\./)?novae/x86_64/airootfs\.sfs$' "$work/iso-files" || fail "wrong installation path"
[[ $(grep -Ec '\.(sfs|squashfs)$' "$work/iso-files") == 1 ]] || fail "expected one system image"
unsquashfs -s "$image"
unsquashfs -l "$image" > "$work/root-files"
if grep -Eq '/novae-rootfs\.squashfs$|/home/novae$|/20-live-autologin\.conf$|/99-novae-live$' "$work/root-files"; then
    fail "nested OS image or live login in the installation source"
fi
grep -Eq '/usr/lib/modules/[^/]+/vmlinuz$' "$work/root-files" || fail "kernel missing from system image"
for path in etc/novae-release etc/novae-lsb-release etc/xdg/kcm-about-distrorc \
    usr/share/icons/hicolor/256x256/apps/novae-linux.png usr/bin/calamares \
    usr/local/lib/novae-installer/{live-user,prepare-target,finish-target,linux.preset} \
    etc/systemd/system/sddm.service.d/20-novae-live.conf etc/skel/.config/kdeglobals; do
    grep -Fxq "squashfs-root/$path" "$work/root-files" || fail "missing $path in shared root"
done
unsquashfs -cat "$image" etc/calamares/modules/unpackfs.conf | \
    cmp - branding/calamares/config/modules/unpackfs.conf
unsquashfs -cat "$image" etc/passwd > "$work/image-passwd"
if grep -q '^novae:' "$work/image-passwd"; then fail "live account was baked into the image"; fi
lsinitcpio -c "$initrd" > "$work/live-initramfs.conf"
grep -Eq '^[[:space:]]*HOOKS=.*\barchiso\b' "$work/live-initramfs.conf" || fail "missing archiso hook"
if grep -Eq '^[[:space:]]*HOOKS=.*\bautodetect\b' "$work/live-initramfs.conf" ||
   grep -Eq 'Running (build )?hook:[[:space:]]*\[autodetect\]' "$log"; then
    fail "autodetect was used during the live image build"
fi
echo 'Verified the boot files, live initramfs, shared offline system and installer source.'

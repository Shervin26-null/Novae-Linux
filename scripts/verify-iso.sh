#!/usr/bin/env bash
# Verify actual Archiso outputs inside the Arch Linux Actions container.
set -Eeuo pipefail
iso=${1:?ISO} work=${2:?archiso work directory} log=${3:?mkarchiso log}
fail() { echo "ISO validation: $*" >&2; exit 1; }
media=$work/iso
image=$media/novae/x86_64/airootfs.sfs
initrd=$media/novae/boot/x86_64/initramfs-linux-novae.img
for f in "$iso" "$image" "$initrd" "$media/novae/boot/x86_64/vmlinuz-linux-novae" \
    "$media/boot/grub/grub.cfg" "$media/boot/grub/themes/novae/"{theme.txt,background.png} \
    "$media/EFI/BOOT/BOOTx64.EFI" "$media/boot/syslinux/isolinux.bin" "$log"; do
    [[ -s $f ]] || fail "missing $f"
done
grub-script-check "$media/boot/grub/grub.cfg"
bash kernel/boot-menus.sh "$media/boot/grub" "$media/boot/syslinux" check
grep -Fq '/boot/grub/themes/novae/theme.txt' "$media/boot/grub/grub.cfg" || fail "missing GRUB theme"
# Check the finished ISO directory records as well as the staging tree.
bsdtar -tf "$iso" >"$work/iso-files"
grep -Eq '^(\./)?novae/x86_64/airootfs\.sfs$' "$work/iso-files" || fail "wrong installation path"
[[ $(grep -Ec '\.(sfs|squashfs)$' "$work/iso-files") == 1 ]] || fail "expected one system image"
for name in vmlinuz-linux-novae initramfs-linux-novae.img; do
    grep -Fxq "novae/boot/x86_64/$name" "$work/iso-files" ||
        grep -Fxq "./novae/boot/x86_64/$name" "$work/iso-files" || fail "missing ISO boot file $name"
done
# Confirm both the ISO and the installer source contain the whole GRUB theme.
theme_dir=packages/novae-branding/payload/usr/share/grub/themes/novae
for asset in "$theme_dir"/*; do
    name=${asset##*/}
    grep -Fxq "boot/grub/themes/novae/$name" "$work/iso-files" ||
        grep -Fxq "./boot/grub/themes/novae/$name" "$work/iso-files" ||
        fail "missing ISO theme asset $name"
    cmp "$asset" "$media/boot/grub/themes/novae/$name"
done
theme_check=$(mktemp -d "$work/check-theme.XXXXXX")
unsquashfs -no-progress -d "$theme_check/root" "$image" usr/share/grub/themes/novae
diff -qr "$theme_dir" "$theme_check/root/usr/share/grub/themes/novae" || fail "installed GRUB theme differs"
rm -rf -- "$theme_check"
unsquashfs -s "$image"
unsquashfs -l "$image" > "$work/root-files"
if grep -Eq '/novae-rootfs\.squashfs$|/home/novae$|/20-live-autologin\.conf$|/99-novae-live$' "$work/root-files"; then
    fail "nested OS image or live login in the installation source"
fi
bundle=${work%/*}/kernel-packages
release=$(<"$bundle/kernel.release")
modules=usr/lib/modules/$release
[[ $(grep -Ec '/usr/lib/modules/[^/]+/vmlinuz$' "$work/root-files") == 1 ]] || fail "expected one installed kernel"
unsquashfs -cat "$image" "$modules/pkgbase" | grep -Fxq linux-novae || fail "wrong packaged kernel"
unsquashfs -cat "$image" "$modules/vmlinuz" | cmp - "$media/novae/boot/x86_64/vmlinuz-linux-novae"
unsquashfs -cat "$image" "$modules/build/.config" | cmp - "$bundle/kernel.config"
unsquashfs -cat "$image" "$modules/build/include/config/kernel.release" | cmp - "$bundle/kernel.release"
for path in "$modules/build/Module.symvers" usr/share/linux-novae/{config,firmware-packages} \
    etc/mkinitcpio.d/linux-novae.preset etc/novae-release etc/novae-lsb-release etc/xdg/kcm-about-distrorc \
    usr/bin/nterm usr/bin/nterm-theme usr/lib/nterm/bin/nterm usr/share/applications/nterm.desktop \
    usr/share/nterm/themes/{NovaeDark,NovaeLight}.conf etc/skel/.config/nterm/{nterm,current-theme}.conf \
    etc/xdg/xdg-terminals.list usr/share/icons/hicolor/scalable/apps/nterm.svg \
    usr/bin/flamewall usr/bin/flamewall-manager usr/lib/flamewall/manage usr/lib/systemd/system/flamewall.service \
    usr/share/applications/flamewall-manager.desktop etc/flamewall/flamewall.conf \
    usr/lib/novae/theme-config.py usr/share/novae/sessions/{sway/sway/config,openbox/openbox/rc.xml} \
    usr/bin/novae-drivers usr/lib/novae-drivers/install usr/share/applications/novae-drivers.desktop \
    usr/share/icons/hicolor/scalable/apps/novae-drivers.svg usr/share/polkit-1/actions/org.novae.drivers.policy \
    usr/bin/novae-devtools usr/bin/novae-welcome usr/lib/novae-devtools/install \
    usr/share/applications/novae-devtools.desktop usr/share/polkit-1/actions/org.novae.devtools.policy \
    usr/share/icons/hicolor/scalable/apps/novae-devtools.svg \
    usr/share/applications/novae-welcome.desktop etc/xdg/autostart/novae-welcome.desktop \
    usr/share/icons/hicolor/scalable/apps/novae-welcome.svg \
    usr/share/icons/hicolor/256x256/apps/novae-linux.png usr/bin/calamares \
    usr/local/lib/novae-installer/{live-user,prepare-target,finish-target,check-kernel,linux-novae.preset} \
    etc/systemd/system/sddm.service.d/20-novae-live.conf usr/share/novae/plasma-defaults/{kdeglobals,plasmarc,kwinrc} \
    usr/lib/calamares/modules/{packagechooser,packages}/module.desc; do
    grep -Fxq "squashfs-root/$path" "$work/root-files" || fail "missing $path in shared root"
done
unsquashfs -cat "$image" etc/calamares/modules/unpackfs.conf | \
    cmp - branding/calamares/config/modules/unpackfs.conf
unsquashfs -cat "$image" etc/calamares/modules/initcpio.conf | \
    cmp - branding/calamares/config/modules/initcpio.conf
unsquashfs -cat "$image" etc/passwd > "$work/image-passwd"
if grep -q '^novae:' "$work/image-passwd"; then fail "live account was baked into the image"; fi
lsinitcpio -c "$initrd" > "$work/live-initramfs.conf"
grep -Eq '^[[:space:]]*HOOKS=.*\barchiso\b' "$work/live-initramfs.conf" || fail "missing archiso hook"
if grep -Eq '^[[:space:]]*HOOKS=.*\bautodetect\b' "$work/live-initramfs.conf" ||
   grep -Eq 'Running (build )?hook:[[:space:]]*\[autodetect\]' "$log"; then
    fail "autodetect was used during the live image build"
fi
echo 'Verified the boot files, live initramfs, shared offline system and installer source.'

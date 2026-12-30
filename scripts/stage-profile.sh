#!/usr/bin/env bash
# Stage just the Archiso boot templates and pacman settings. A clean overlay
# avoids importing the releng root login, networkd, SSH and live-only services.
set -Eeuo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
dest=${1:?pass an empty staging directory}
releng=${2:-/usr/share/archiso/configs/releng}
[[ ! -e $dest ]] || { echo "Refusing to overwrite '$dest'" >&2; exit 1; }
install -d "$dest"
cp -a "$releng"/{pacman.conf,grub,syslinux} "$dest/"
cp -a profile/{profiledef.sh,packages.x86_64,airootfs} "$dest/"
cp -a overlay/. "$dest/airootfs/"
install -Dm755 kernel/check-system.sh "$dest/airootfs/usr/local/lib/novae-installer/check-kernel"
# Ignore an obsolete preset if this archive was unpacked over a previous checkout.
rm -f -- "$dest/airootfs/etc/mkinitcpio.d/linux.preset" "$dest/airootfs/usr/local/lib/novae-installer/linux.preset"
chmod 0755 "$dest/airootfs/root/customize_airootfs.sh" \
    "$dest/airootfs/usr/local/lib/novae-installer/"{live-user,launch,prepare-target,finish-target}
install -d "$dest/grub/themes/novae"
# Include the row controls, fonts and license alongside the shared theme.
cp -a packages/novae-branding/payload/usr/share/grub/themes/novae/. "$dest/grub/themes/novae/"
python3 scripts/patch-grub.py "$dest/grub/grub.cfg"
# Only touch boot configuration. grep returning no matches must not fail CI.
for cfg in "$dest/syslinux/"*.cfg "$dest/grub/"*.cfg; do
    sed -i -e 's/Arch Linux/Novae Linux/g' -e 's/ArchISO/Novae Live/g' "$cfg"
done
bash kernel/boot-menus.sh "$dest/grub" "$dest/syslinux" patch
magick branding/grub/novae-grub-background.webp -resize '640x480!' -strip "PNG24:$dest/syslinux/splash.png"

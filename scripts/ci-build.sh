#!/usr/bin/env bash
set -Eeuo pipefail
trap 'rc=$?; echo "ERROR: Novae ISO build failed at line ${LINENO} (exit ${rc})." >&2; exit "$rc"' ERR
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

export MAKEFLAGS="-j$(nproc)"
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(date +%s)}"

pacman -Syu --noconfirm --needed archiso arch-install-scripts syslinux efibootmgr dosfstools mtools mkinitcpio mkinitcpio-archiso mkinitcpio-nfs-utils base-devel squashfs-tools grub imagemagick librsvg python-yaml rsync git pacman-contrib sudo

# Build reproducible package artifacts as an unprivileged user.
if ! id novae-builder >/dev/null 2>&1; then useradd --create-home --uid 1001 --groups wheel novae-builder; fi
printf '%s\n' 'novae-builder ALL=(ALL:ALL) NOPASSWD: /usr/bin/pacman' > /etc/sudoers.d/10-novae-builder
chmod 0440 /etc/sudoers.d/10-novae-builder
visudo -cf /etc/sudoers.d/10-novae-builder
chown -R novae-builder:novae-builder packages
# Synchronize all branding source files into the package payload before image conversion.
bash scripts/sync-branding.sh

# Convert the two user-provided WEBP files to formats supported by GRUB/Plymouth/Qt.
magick branding/grub/novae-grub-background.webp -resize 1920x1080^ -gravity center -extent 1920x1080 -strip PNG24:packages/novae-branding/payload/usr/share/grub/themes/novae/background.png
magick branding/grub/novae-grub-background.webp -resize 1920x1080^ -gravity center -extent 1920x1080 -strip PNG24:packages/novae-branding/payload/usr/share/plymouth/themes/novae/background.png
magick branding/grub/novae-grub-background.webp -resize 1920x1080^ -gravity center -extent 1920x1080 -strip PNG24:packages/novae-branding/payload/usr/share/sddm/themes/novae/background.png
magick branding/wallpapers/novae-wallpaper.webp -resize 1920x1080^ -gravity center -extent 1920x1080 -strip PNG24:packages/novae-branding/payload/usr/share/backgrounds/novae/novae-wallpaper.png
magick branding/wallpapers/novae-wallpaper.webp -resize 1920x1080^ -gravity center -extent 1920x1080 -strip PNG24:packages/novae-branding/payload/usr/share/wallpapers/Novae/contents/images/1920x1080.png
magick branding/logos/novae-logo.svg -background none -resize 512x512 packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-logo.png
magick branding/logos/novae-icon.svg -background none -resize 256x256 packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-icon.png
magick branding/wallpapers/novae-wallpaper.webp -resize 1920x1080^ -gravity center -extent 1920x1080 -strip PNG24:packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-installer.png
cp branding/wallpapers/Novae/metadata.json packages/novae-branding/payload/usr/share/wallpapers/Novae/metadata.json

# Rebuild local packages after all generated image payloads have been staged.
rm -f packages/novae-branding/*.pkg.tar.zst packages/novae-release/*.pkg.tar.zst
chown -R novae-builder:novae-builder packages
su novae-builder -c "cd '$ROOT/packages/novae-branding' && makepkg --noconfirm --nodeps --skipchecksums"
su novae-builder -c "cd '$ROOT/packages/novae-release' && makepkg --noconfirm --nodeps --skipchecksums"

# Calamares is not in the official Arch repositories; build its AUR package for the live ISO.
AUR_DIR="$ROOT/work/aur-calamares"
mkdir -p "$ROOT/work"
rm -rf "$AUR_DIR"
git clone https://aur.archlinux.org/calamares.git "$AUR_DIR"
chown -R novae-builder:novae-builder "$AUR_DIR"
mkdir -p "$AUR_DIR"

su novae-builder -c \
    "cd '$AUR_DIR' && PKGDEST='$AUR_DIR' makepkg --syncdeps --noconfirm --cleanbuild"
CALAMARES_PKG=""

while IFS= read -r -d '' candidate; do
    pkg_name="$(
        bsdtar -xOf "$candidate" .PKGINFO |
        sed -n 's/^pkgname = //p' |
        head -n1
    )"

    if [[ "$pkg_name" == "calamares" ]]; then
        CALAMARES_PKG="$candidate"
        break
    fi
done < <(
    find "$AUR_DIR" -maxdepth 1 -type f \
        -name '*.pkg.tar.*' -print0
)

if [[ -z "$CALAMARES_PKG" ]]; then
    echo "ERROR: Calamares runtime package not found!" >&2
    find "$AUR_DIR" -maxdepth 1 -type f -print >&2
    exit 1
fi

echo "Selected Calamares runtime package: $CALAMARES_PKG"
rm -f packages/novae-calamares/*.pkg.tar.zst
chown -R novae-builder:novae-builder packages/novae-calamares
su novae-builder -c "cd '$ROOT/packages/novae-calamares' && makepkg --noconfirm --nodeps --skipchecksums"

# Build a full target system root filesystem. This is the filesystem Calamares installs.
ROOTFS="$ROOT/work/target-root"
rm -rf "$ROOTFS"
mkdir -p "$ROOTFS" "$ROOT/work" "$ROOT/out"
TARGET_PACKAGES=(
  base linux-firmware mkinitcpio networkmanager sudo bash-completion
  plasma-desktop plasma-workspace plasma-nm konsole dolphin ark kate
  sddm sddm-kcm qt6-virtualkeyboard kitty fastfetch grub aurorae efibootmgr os-prober
  plymouth polkit polkit-kde-agent pipewire pipewire-alsa pipewire-pulse wireplumber
  xorg-server xorg-xwayland mesa vulkan-radeon vulkan-intel intel-ucode amd-ucode
  noto-fonts noto-fonts-emoji ttf-dejavu qt6-imageformats
  dosfstools btrfs-progs xfsprogs ntfs-3g exfatprogs cryptsetup lvm2
)
pacstrap -K -C /etc/pacman.conf "$ROOTFS" "${TARGET_PACKAGES[@]}"
ln -sfn /usr/lib/systemd/system/graphical.target "$ROOTFS/etc/systemd/system/default.target"
pacman --root "$ROOTFS" --dbpath "$ROOTFS/var/lib/pacman" -U --noconfirm packages/novae-branding/*.pkg.tar.zst packages/novae-release/*.pkg.tar.zst

# /etc/os-release and /etc/issue are Novae overrides; their backing files are package-owned.
rm -f "$ROOTFS/etc/os-release" "$ROOTFS/etc/issue"
ln -s /etc/novae-release "$ROOTFS/etc/os-release"
ln -s /etc/novae-issue "$ROOTFS/etc/issue"
arch-chroot "$ROOTFS" novae-apply-system-config
# Configure a portable installed-system initramfs.
python3 - "$ROOTFS/etc/mkinitcpio.conf" <<'PYEDIT'
import pathlib, re, sys

p = pathlib.Path(sys.argv[1])
s = p.read_text()
pattern = re.compile(r'(?m)^HOOKS=\(([^)]*)\)')
m = pattern.search(s)
if not m:
    raise SystemExit("ERROR: Could not find HOOKS in target mkinitcpio.conf")

hooks = [h for h in m.group(1).split() if h != "autodetect"]
if "plymouth" not in hooks:
    for anchor in ("udev", "systemd"):
        if anchor in hooks:
            hooks.insert(hooks.index(anchor) + 1, "plymouth")
            break

s = pattern.sub("HOOKS=(" + " ".join(hooks) + ")", s, count=1)
p.write_text(s)
print("Target initramfs hooks:", " ".join(hooks))
PYEDIT

# Install the kernel only after Novae's initramfs configuration is ready.
# Pacman's automatic mkinitcpio hook will now use the Novae configuration.
pacstrap -K -C /etc/pacman.conf "$ROOTFS" linux

arch-chroot "$ROOTFS" systemctl enable NetworkManager.service sddm.service
arch-chroot "$ROOTFS" mkinitcpio -P

# Create the offline filesystem image and make it part of the live ISO.
mkdir -p profile/airootfs/opt/novae
mksquashfs "$ROOTFS" profile/airootfs/opt/novae/novae-rootfs.squashfs -comp zstd -Xcompression-level 15 -noappend

# The live ISO installs the same Novae packages through a temporary local pacman repository.

# Archiso's releng profile supplies the upstream BIOS/UEFI boot machinery; the Novae overlay replaces identity.
PROFILE="$ROOT/work/archiso-profile"
rm -rf "$PROFILE"
cp -a /usr/share/archiso/configs/releng "$PROFILE"
cp profile/profiledef.sh "$PROFILE/profiledef.sh"
cp profile/packages.x86_64 "$PROFILE/packages.x86_64"
cp -a profile/airootfs/. "$PROFILE/airootfs/"
mkdir -p "$PROFILE/novae-repo"
cp "$CALAMARES_PKG" packages/novae-branding/*.pkg.tar.zst packages/novae-release/*.pkg.tar.zst packages/novae-calamares/*.pkg.tar.zst "$PROFILE/novae-repo/"
repo-add "$PROFILE/novae-repo/novae-local.db.tar.gz" "$PROFILE/novae-repo/"*.pkg.tar.zst
cat >> "$PROFILE/pacman.conf" <<REPO

[novae-local]
SigLevel = Optional TrustAll
Server = file://$PROFILE/novae-repo
REPO

# Live environment setup: an auto-login user, desktop and installer launcher.
mkdir -p "$PROFILE/airootfs/etc/sddm.conf.d" "$PROFILE/airootfs/etc/sudoers.d" "$PROFILE/airootfs/etc/polkit-1/rules.d" "$PROFILE/airootfs/etc/systemd/system"
ln -sfn /usr/lib/systemd/system/graphical.target "$PROFILE/airootfs/etc/systemd/system/default.target"
cat > "$PROFILE/airootfs/etc/sddm.conf.d/20-live-autologin.conf" <<'CONF'
[Autologin]
User=novae
Session=plasma
Relogin=false
CONF
cat > "$PROFILE/airootfs/etc/sudoers.d/99-novae-live" <<'SUDO'
novae ALL=(ALL:ALL) NOPASSWD: ALL
SUDO
chmod 0440 "$PROFILE/airootfs/etc/sudoers.d/99-novae-live"
cat > "$PROFILE/airootfs/etc/polkit-1/rules.d/49-novae-live.rules" <<'POLKIT'
polkit.addRule(function(action, subject) {
    if (subject.user == "novae") return polkit.Result.YES;
});
POLKIT
chmod +x "$PROFILE/airootfs/root/customize_airootfs.sh"

# Ensure the custom Novae logo is available to the system and menu.
mkdir -p "$PROFILE/grub/themes/novae"
cp packages/novae-branding/payload/usr/share/grub/themes/novae/* "$PROFILE/grub/themes/novae/"
[[ -f "$PROFILE/grub/grub.cfg" ]] || { echo "Archiso releng profile has no grub/grub.cfg" >&2; exit 1; }
python3 scripts/patch-grub.py "$PROFILE/grub/grub.cfg"
if [[ -d "$PROFILE/syslinux" ]]; then
  grep -rlZ 'Arch Linux' "$PROFILE/syslinux" | xargs -0 -r sed -i 's/Arch Linux/Novae Linux/g'
fi
if [[ -d "$PROFILE/efiboot" ]]; then
  grep -rlZ 'Arch Linux' "$PROFILE/efiboot" | xargs -0 -r sed -i 's/Arch Linux/Novae Linux/g'
fi
# Replace remaining human-facing upstream labels in the live root, leaving package IDs untouched.
for tree in "$PROFILE/airootfs/etc" "$PROFILE/airootfs/usr/share/applications"; do
  if [[ -d "$tree" ]]; then grep -rlZ 'Arch Linux' "$tree" | xargs -0 -r sed -i 's/Arch Linux/Novae Linux/g'; fi
done
NOVAE_BUILD_VALIDATION=true bash scripts/validate.sh

# Archiso build with verbose output retained in Actions logs.
mkarchiso -v -w "$ROOT/work/archiso-work" -o "$ROOT/out" "$PROFILE"

ISO="$(find "$ROOT/out" -maxdepth 1 -type f -name '*.iso' -print -quit)"
[[ -n "$ISO" ]] || { echo 'No ISO was produced by mkarchiso.' >&2; exit 1; }
sha256sum "$ISO" > "$ISO.sha256"
{
  echo "Novae Linux 0.1"
  echo "Build UTC: $(date -u +%FT%TZ)"
  echo "ISO: $(basename "$ISO")"
  echo "Root filesystem: embedded squashfs; Calamares unpackfs"
  echo "Base: Arch Linux repositories / pacman; user-facing ID: novae"
} > "$ROOT/out/build-manifest.txt"
echo "Built ISO: $ISO"

#!/usr/bin/env bash
set -Eeuo pipefail
trap 'rc=$?; echo "ERROR: Novae ISO build failed at line ${LINENO} (exit ${rc})." >&2; exit "$rc"' ERR
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

export MAKEFLAGS="-j$(nproc)"
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(date +%s)}"

# Archiso and the build container share pacman's normal download cache.
# Locally rebuilt packages can keep a filename across different commits.
prune_iso_downloads() {
    rm -f -- /var/cache/pacman/pkg/{novae-*,linux-novae-*,calamares-*,flamewall-*,nterm-*}.pkg.tar.* \
        /var/cache/pacman/pkg/*.part
}
prune_iso_downloads
pacman -Syu ccache --noconfirm --needed qt6-base hicolor-icon-theme archiso arch-install-scripts diffutils syslinux efibootmgr dosfstools mtools mkinitcpio mkinitcpio-archiso mkinitcpio-nfs-utils base-devel squashfs-tools grub ttf-dejavu imagemagick librsvg python-yaml rsync git pacman-contrib sudo

# Accept exactly the three verified packages from this run's kernel job.
kernel_dir="$ROOT/work/kernel-packages"
bash kernel/check-bundle.sh "$kernel_dir"

nterm_dir="$ROOT/work/nterm-package"
(cd "$nterm_dir" && sha256sum -c SHA256SUMS)
nterm=("$nterm_dir"/nterm-*.pkg.tar.zst)
[[ ${#nterm[@]} == 1 && -s ${nterm[0]} ]]
[[ $(pacman -Qqp "${nterm[0]}") == nterm ]]

fw_dir="$ROOT/work/flamewall-package"
(cd "$fw_dir" && sha256sum -c SHA256SUMS)
fw=("$fw_dir"/flamewall-*.pkg.tar.zst)
[[ ${#fw[@]} == 1 && -s ${fw[0]} ]]
[[ $(pacman -Qqp "${fw[0]}") == flamewall ]]

drivers_dir="$ROOT/work/drivers-package"
(cd "$drivers_dir" && sha256sum -c SHA256SUMS)
drivers=("$drivers_dir"/novae-drivers-*.pkg.tar.zst)
[[ ${#drivers[@]} == 1 && -s ${drivers[0]} ]]
[[ $(pacman -Qqp "${drivers[0]}") == novae-drivers ]]

welcome_dir="$ROOT/work/welcome-package"
(cd "$welcome_dir" && sha256sum -c SHA256SUMS)
welcome=("$welcome_dir"/novae-welcome-*.pkg.tar.zst)
[[ ${#welcome[@]} == 1 && -s ${welcome[0]} ]]
[[ $(pacman -Qqp "${welcome[0]}") == novae-welcome ]]

# Consume the separately built and smoke-tested welcome package.

devtools_dir="$ROOT/work/devtools-package"
(cd "$devtools_dir" && sha256sum -c SHA256SUMS)
devtools=("$devtools_dir"/novae-devtools-*.pkg.tar.zst)
[[ ${#devtools[@]} == 1 && -s ${devtools[0]} ]]
[[ $(pacman -Qqp "${devtools[0]}") == novae-devtools ]]

# Build reproducible package artifacts as an unprivileged user.
if ! id novae-builder >/dev/null 2>&1; then useradd --create-home --uid 1001 --groups wheel novae-builder; fi
printf '%s\n' 'novae-builder ALL=(ALL:ALL) NOPASSWD: /usr/bin/pacman' > /etc/sudoers.d/10-novae-builder
chmod 0440 /etc/sudoers.d/10-novae-builder
visudo -cf /etc/sudoers.d/10-novae-builder
chown -R novae-builder:novae-builder packages kernel/linux-novae kernel/linux-novae-firmware
# Synchronize all branding source files into the package payload before image conversion.
bash scripts/sync-branding.sh
bash scripts/validate.sh

# Generate the same two GRUB bitmap fonts for the ISO and the installed system.
# The standard Unicode font remains loaded for glyphs outside these ranges.
grub_theme=packages/novae-branding/payload/usr/share/grub/themes/novae
for size in 18 20; do
    grub-mkfont --name=Novae --size="$size" --range=32-591,768-1327,8192-8303,8592-8601 \
        --output="$grub_theme/novae-$size.pf2" /usr/share/fonts/TTF/DejaVuSans.ttf
done
install -m0644 /usr/share/licenses/ttf-dejavu/LICENSE "$grub_theme/LICENSE-DejaVu"

# Convert the two user-provided WEBP files to formats supported by GRUB/Plymouth/Qt.
magick branding/grub/novae-grub-background.webp -resize 1920x1080^ -gravity center -extent 1920x1080 -strip PNG24:packages/novae-branding/payload/usr/share/grub/themes/novae/background.png
cp packages/novae-branding/payload/usr/share/grub/themes/novae/background.png packages/novae-branding/payload/usr/share/plymouth/themes/novae/background.png
cp packages/novae-branding/payload/usr/share/grub/themes/novae/background.png packages/novae-branding/payload/usr/share/sddm/themes/novae/background.png
magick branding/wallpapers/novae-wallpaper.webp -resize 1920x1080^ -gravity center -extent 1920x1080 -strip PNG24:packages/novae-branding/payload/usr/share/backgrounds/novae/novae-wallpaper.png
magick branding/wallpapers/novae-wallpaper-light.webp -strip PNG24:packages/novae-branding/payload/usr/share/backgrounds/novae/novae-wallpaper-light.png
cp packages/novae-branding/payload/usr/share/backgrounds/novae/novae-wallpaper.png packages/novae-branding/payload/usr/share/wallpapers/Novae/contents/images/1920x1080.png
cp packages/novae-branding/payload/usr/share/icons/hicolor/512x512/apps/novae-linux.png packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-logo.png
cp packages/novae-branding/payload/usr/share/icons/hicolor/256x256/apps/novae-linux.png packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-icon.png
cp packages/novae-branding/payload/usr/share/backgrounds/novae/novae-wallpaper.png packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-installer.png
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
cal_cache="$ROOT/work/iso-cache/calamares"
mkdir -p "$cal_cache"
chown -hR novae-builder:novae-builder "$AUR_DIR" "$cal_cache"
runuser -u novae-builder -- bash "$ROOT/scripts/build-calamares.sh" "$AUR_DIR" "$cal_cache"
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
        -name '*.pkg.tar.*' ! -name '*.sig' -print0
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

# One shared offline system. mkarchiso compresses it exactly once.
PROFILE="$ROOT/work/archiso-profile"
WORK="$ROOT/work/archiso-work"
mkdir -p "$ROOT/out"
rm -rf -- "$PROFILE" "$WORK"
bash scripts/stage-profile.sh "$PROFILE"
mkdir -p "$PROFILE/novae-repo"
cp "$kernel_dir"/*.pkg.tar.zst "${devtools[0]}" "${welcome[0]}" "${drivers[0]}" "${fw[0]}" "${nterm[0]}" "$CALAMARES_PKG" packages/novae-branding/*.pkg.tar.zst packages/novae-release/*.pkg.tar.zst packages/novae-calamares/*.pkg.tar.zst "$PROFILE/novae-repo/"
repo-add "$PROFILE/novae-repo/novae-local.db.tar.gz" "$PROFILE/novae-repo/"*.pkg.tar.zst
cat >> "$PROFILE/pacman.conf" <<REPO

[novae-local]
SigLevel = Optional TrustAll
Server = file://$PROFILE/novae-repo
REPO

# Free AUR sources and debug objects before assembling the ISO.
rm -rf -- "$AUR_DIR"
NOVAE_BUILD_VALIDATION=true bash scripts/validate.sh
echo 'Building one Novae system for the live session and offline installation.'
mkarchiso -v -C "$PROFILE/pacman.conf" -w "$WORK" -o "$ROOT/out" "$PROFILE" \
    2>&1 | tee "$ROOT/work/mkarchiso.log"
shopt -s nullglob
images=("$ROOT/out/"*.iso)
(( ${#images[@]} == 1 )) || { echo "Expected exactly one ISO, found ${#images[@]}." >&2; exit 1; }
ISO="${images[0]}"
bash scripts/verify-iso.sh "$ISO" "$WORK" "$ROOT/work/mkarchiso.log"
(
    cd "$ROOT/out"
    sha256sum "${ISO##*/}" > "${ISO##*/}.sha256"
    sha256sum -c "${ISO##*/}.sha256"
)
{
    printf 'Novae Linux 0.1\nBuild UTC: %s\nISO: %s\n' "$(date -u +%FT%TZ)" "${ISO##*/}"
    printf 'ISO bytes: %s\n' "$(stat -c %s "$ISO")"
    printf 'Shared filesystem bytes: %s\n' "$(stat -c %s "$WORK/iso/novae/x86_64/airootfs.sfs")"
    printf 'Kernel: %s\n' "$(<"$kernel_dir/kernel.release")"
    cat "$kernel_dir/build-inputs"
    echo 'Single offline root, zstd level 15, 1 MiB blocks.'
} | tee "$ROOT/out/build-manifest.txt"

# Keep a single version of each downloaded upstream package.
prune_iso_downloads
paccache -r -k 1 -c /var/cache/pacman/pkg
du -sh /var/cache/pacman/pkg "$cal_cache"

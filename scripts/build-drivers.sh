#!/usr/bin/env bash
# Run only in the disposable archlinux:latest package build container.
set -Eeuo pipefail
report_failure() {
    echo "Drivers build failed at line $1 (exit $2)" >&2
    exit "$2"
}
trap 'report_failure "$LINENO" "$?"' ERR
cd "$(dirname "${BASH_SOURCE[0]}")/.."
(( EUID == 0 )) || { echo "Use the Drivers GitHub Actions job." >&2; exit 1; }

pacman -Syu --noconfirm --needed diffutils base-devel gcc-libs hwdata kmod qt6-base qt6-svg polkit \
    hicolor-icon-theme ttf-dejavu desktop-file-utils
if ! id novae-builder >/dev/null 2>&1; then
    useradd --create-home novae-builder
fi
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cp -a packages/novae-drivers/. "$stage/"
chown -R novae-builder:novae-builder "$stage"
build() {
    (cd "$stage" && runuser -u novae-builder -- env MAKEFLAGS="-j$(nproc)" "$@")
}
build makepkg --printsrcinfo >"$stage/generated.srcinfo"
diff -u \
    <(sed '/^[[:space:]]*$/d' "$stage/.SRCINFO" | LC_ALL=C sort) \
    <(sed '/^[[:space:]]*$/d' "$stage/generated.srcinfo" | LC_ALL=C sort)
build makepkg --cleanbuild --noconfirm
packages=("$stage"/novae-drivers-*.pkg.tar.zst)
[[ ${#packages[@]} == 1 && -s ${packages[0]} ]]
pacman -U --noconfirm "${packages[0]}"
for file in /usr/bin/novae-drivers /usr/lib/novae-drivers/install \
    /usr/share/polkit-1/actions/org.novae.drivers.policy \
    /usr/share/applications/novae-drivers.desktop \
    /usr/share/icons/hicolor/scalable/apps/novae-drivers.svg; do
    [[ $(pacman -Qqo "$file") == novae-drivers ]]
done
[[ ! -u /usr/lib/novae-drivers/install ]]
# Check the allowlist against real enabled repository names. Only the app is installed here.
pacman -Slq core extra | LC_ALL=C sort -u >"$stage/available"
novae-drivers --list-packages | LC_ALL=C sort -u >"$stage/requested"
LC_ALL=C comm -23 "$stage/requested" "$stage/available" >"$stage/missing"
if [[ -s $stage/missing ]]; then
    echo "Drivers catalog entries missing from core/extra:" >&2
    cat "$stage/missing" >&2
    exit 1
fi
echo "Resolved $(wc -l <"$stage/requested") Drivers packages."
pacman -U --noconfirm "${packages[0]}"
pacman -Qkk novae-drivers
build env QT_QPA_PLATFORM=offscreen novae-drivers --smoke-test

dest="$PWD/work/drivers-package"
mkdir -p "$dest"
install -m0644 "${packages[0]}" "$dest/"
(cd "$dest" && sha256sum novae-drivers-*.pkg.tar.zst >SHA256SUMS)

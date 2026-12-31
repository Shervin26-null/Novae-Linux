#!/usr/bin/env bash
# Run only in the disposable archlinux:latest package build container.
set -Eeuo pipefail
report_failure() {
    echo "DevTools build failed at line $1 (exit $2)" >&2
    exit "$2"
}
trap 'report_failure "$LINENO" "$?"' ERR
cd "$(dirname "${BASH_SOURCE[0]}")/.."
(( EUID == 0 )) || { echo "Use the DevTools GitHub Actions job." >&2; exit 1; }

pacman -Syu --noconfirm --needed diffutils base-devel gcc-libs qt6-base qt6-svg polkit \
    hicolor-icon-theme ttf-dejavu desktop-file-utils
if ! id novae-builder >/dev/null 2>&1; then
    useradd --create-home novae-builder
fi
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cp -a packages/novae-devtools/. "$stage/"
chown -R novae-builder:novae-builder "$stage"
build() {
    (cd "$stage" && runuser -u novae-builder -- env MAKEFLAGS="-j$(nproc)" "$@")
}
build makepkg --printsrcinfo >"$stage/generated.srcinfo"
diff -u \
    <(sed '/^[[:space:]]*$/d' "$stage/.SRCINFO" | LC_ALL=C sort) \
    <(sed '/^[[:space:]]*$/d' "$stage/generated.srcinfo" | LC_ALL=C sort)
build makepkg --cleanbuild --noconfirm
(cd "$stage/src" && runuser -u novae-builder -- env QT_QPA_PLATFORM=offscreen ./tests --light)
packages=("$stage"/novae-devtools-*.pkg.tar.zst)
[[ ${#packages[@]} == 1 && -s ${packages[0]} ]]
pacman -U --noconfirm "${packages[0]}"
for file in /usr/bin/novae-devtools /usr/lib/novae-devtools/install \
    /usr/share/polkit-1/actions/org.novae.devtools.policy \
    /usr/share/applications/novae-devtools.desktop \
    /usr/share/icons/hicolor/scalable/apps/novae-devtools.svg; do
    [[ $(pacman -Qqo "$file") == novae-devtools ]]
done
[[ ! -u /usr/lib/novae-devtools/install ]]
# Check every card against real enabled repository names. Never install the catalog here.
pacman -Slq core extra | LC_ALL=C sort -u >"$stage/available"
novae-devtools --list-packages | LC_ALL=C sort -u >"$stage/requested"
LC_ALL=C comm -23 "$stage/requested" "$stage/available" >"$stage/missing"
if [[ -s $stage/missing ]]; then
    echo "DevTools catalog entries missing from core/extra:" >&2
    cat "$stage/missing" >&2
    exit 1
fi
echo "Resolved $(wc -l <"$stage/requested") DevTools packages."
pacman -U --noconfirm "${packages[0]}"
pacman -Qkk novae-devtools
build env QT_QPA_PLATFORM=offscreen novae-devtools --smoke-test

dest="$PWD/work/devtools-package"
mkdir -p "$dest"
install -m0644 "${packages[0]}" "$dest/"
(cd "$dest" && sha256sum novae-devtools-*.pkg.tar.zst >SHA256SUMS)

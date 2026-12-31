#!/usr/bin/env bash
# Build and verify the Novae Welcome package in archlinux:latest.
set -Eeuo pipefail
trap 'rc=$?; echo "Novae Welcome build failed at line ${LINENO} (exit ${rc})." >&2; exit "$rc"' ERR
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
(( EUID == 0 )) || { echo "Use the Novae Welcome GitHub Actions job." >&2; exit 1; }
pacman -Syu --noconfirm --needed base-devel gcc-libs qt6-base hicolor-icon-theme desktop-file-utils
if ! id novae-builder >/dev/null 2>&1; then useradd --create-home novae-builder; fi
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cp -a packages/novae-welcome/. "$stage/"
chown -R novae-builder:novae-builder "$stage"
build() { (cd "$stage" && runuser -u novae-builder -- env MAKEFLAGS="-j$(nproc)" "$@"); }
build makepkg --printsrcinfo >"$stage/generated.srcinfo"
diff -u \
    <(sed '/^[[:space:]]*$/d' "$stage/.SRCINFO" | LC_ALL=C sort) \
    <(sed '/^[[:space:]]*$/d' "$stage/generated.srcinfo" | LC_ALL=C sort)
build makepkg --cleanbuild --noconfirm
packages=("$stage"/novae-welcome-*.pkg.tar.zst)
[[ ${#packages[@]} == 1 && -s ${packages[0]} ]]
pacman -U --noconfirm "${packages[0]}"
for file in /usr/bin/novae-welcome /usr/share/applications/novae-welcome.desktop \
    /etc/xdg/autostart/novae-welcome.desktop \
    /usr/share/icons/hicolor/scalable/apps/novae-welcome.svg; do
    [[ $(pacman -Qqo "$file") == novae-welcome ]]
done
pacman -Qkk novae-welcome
runuser -u novae-builder -- env QT_QPA_PLATFORM=offscreen "$stage/src/novae-welcome" --smoke-test
mkdir -p work/welcome-package
install -m0644 "${packages[0]}" work/welcome-package/
(cd work/welcome-package && sha256sum novae-welcome-*.pkg.tar.zst >SHA256SUMS)
echo "Novae Welcome package built, installed and smoke-tested."

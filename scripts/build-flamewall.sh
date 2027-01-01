#!/usr/bin/env bash
# Runs only in the isolated Actions package container.
set -Eeuo pipefail
trap 'echo "Flamewall package failed on line $LINENO" >&2' ERR
cd "$(dirname "$0")/.."
pacman -Syu --noconfirm --needed base-devel gcc-libs diffutils python iptables systemd qt6-base qt6-svg \
    polkit hicolor-icon-theme ttf-dejavu desktop-file-utils
id novae-builder >/dev/null 2>&1 || useradd -m novae-builder
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cp -a packages/flamewall/. "$stage/"
chown -R novae-builder:novae-builder "$stage"
build() { (cd "$stage" && runuser -u novae-builder -- "$@"); }
build makepkg --printsrcinfo >"$stage/generated"
diff -u <(sed '/^[[:space:]]*$/d' "$stage/.SRCINFO" | LC_ALL=C sort) \
        <(sed '/^[[:space:]]*$/d' "$stage/generated" | LC_ALL=C sort)
build makepkg --cleanbuild --noconfirm
packages=("$stage"/flamewall-*.pkg.tar.zst)
[[ ${#packages[@]} == 1 && -s ${packages[0]} ]]
pacman -U --noconfirm "${packages[0]}"
for file in /usr/bin/{flamewall,flamewall-manager} /usr/lib/flamewall/manage /etc/flamewall/flamewall.conf \
    /usr/lib/systemd/system/flamewall.service /usr/share/applications/flamewall-manager.desktop; do
    [[ $(pacman -Qqo "$file") == flamewall ]]
done
build env QT_QPA_PLATFORM=offscreen flamewall-manager --smoke-test
flamewall --version
flamewall --dry-run allow 443/tcp >/dev/null
grep -qx 'ENABLED=no' /etc/flamewall/flamewall.conf
printf '\n# Novae preservation test\n' >> /etc/flamewall/flamewall.conf
pacman -U --noconfirm "${packages[0]}"
grep -Fxq '# Novae preservation test' /etc/flamewall/flamewall.conf
dest="$PWD/work/flamewall-package"
mkdir -p "$dest"
install -m0644 "${packages[0]}" "$dest/"
(cd "$dest" && sha256sum flamewall-*.pkg.tar.zst >SHA256SUMS)

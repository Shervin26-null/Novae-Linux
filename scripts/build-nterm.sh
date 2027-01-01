#!/usr/bin/env bash
# Run only in the clean Arch CI container. Build with an unprivileged user.
set -Eeuo pipefail
trap 'rc=$?; echo "nterm package check failed on line $LINENO (exit $rc)" >&2; exit "$rc"' ERR
cd "$(dirname "$0")/.."
(( EUID == 0 )) || { echo 'Use the Package nterm workflow.' >&2; exit 1; }
pacman -Syu --noconfirm --needed base-devel desktop-file-utils git \
    xorg-server-xvfb xorg-xdpyinfo dbus mesa ttf-dejavu xdg-terminal-exec
useradd --create-home nterm-build
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cp -a packages/nterm/. "$stage/"
chown -R nterm-build:nterm-build "$stage"
build() { (cd "$stage" && runuser -u nterm-build -- "$@"); }
build makepkg --printsrcinfo >"$stage/generated.srcinfo"
diff -u <(sed '/^[[:space:]]*$/d' "$stage/.SRCINFO" | LC_ALL=C sort) \
        <(sed '/^[[:space:]]*$/d' "$stage/generated.srcinfo" | LC_ALL=C sort)
mapfile -t deps < <(awk '$1 == "depends" || $1 == "makedepends" || $1 == "checkdepends" {print $3}' "$stage/generated.srcinfo")
pacman -S --needed --noconfirm -- "${deps[@]}"
build makepkg --cleanbuild --noconfirm
packages=("$stage"/nterm-*.pkg.tar.zst)
[[ ${#packages[@]} == 1 && -s ${packages[0]} ]]
pacman -U --noconfirm "${packages[0]}"
for file in /usr/bin/nterm /usr/bin/nterm-theme /usr/share/applications/nterm.desktop \
    /usr/lib/nterm/bin/nterm /usr/share/nterm/themes/{NovaeDark,NovaeLight}.conf \
    /etc/skel/.config/nterm/{nterm,current-theme}.conf; do
    [[ $(pacman -Qqo "$file") == nterm ]]
done
pacman -Qkk nterm
install -Dm0644 branding/desktop/terminal/xdg-terminals.list /etc/xdg/xdg-terminals.list
dbus-uuidgen --ensure
build dbus-run-session -- bash -eu <<'TEST'
cd "$HOME"
export XDG_CONFIG_HOME="$HOME/test config" XDG_RUNTIME_DIR="$HOME/runtime"
export DISPLAY=:93 LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe
install -d -m700 "$XDG_RUNTIME_DIR"
Xvfb "$DISPLAY" -screen 0 1280x720x24 -nolisten tcp & server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
for i in {1..60}; do xdpyinfo >/dev/null 2>&1 && break; sleep .1; done
xdpyinfo >/dev/null
nterm --version
for mode in Dark Light; do
    if [[ $mode == Light ]]; then nterm-theme light; fi
    timeout 60 xdg-terminal-exec -- /usr/bin/sh -c 'printf "%s\n" "$TERM" > "$HOME/term-result"'
    grep -Fxq xterm-kitty "$HOME/term-result"
    rm "$HOME/term-result"
    cmp "$XDG_CONFIG_HOME/nterm/current-theme.conf" "/usr/share/nterm/themes/Novae$mode.conf"
    cmp "$XDG_CONFIG_HOME/nterm/nterm.conf" /usr/share/nterm/nterm.conf
done
[[ ! -e "$XDG_CONFIG_HOME/kitty" ]]
TEST
mkdir -p work/nterm-package
install -m0644 "${packages[0]}" work/nterm-package/
(cd work/nterm-package && sha256sum nterm-*.pkg.tar.zst >SHA256SUMS)

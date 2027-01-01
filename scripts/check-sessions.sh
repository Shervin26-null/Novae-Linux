#!/usr/bin/env bash
# Execute the actual WM parsers in an isolated Arch CI container.
set -Eeuo pipefail
cd "$(dirname "$0")/.."
pacman -Syu --noconfirm --needed sway swaybg openbox rofi python python-yaml ttf-dejavu \
    xorg-server-xvfb xorg-xdpyinfo cosmic-theme-bundles
useradd -m novae-test
# The packaged sway carries cap_sys_nice. Headless checks need no capabilities.
install -m755 /usr/bin/sway /usr/local/bin/sway-headless
install -d /usr/share/novae
cp -a branding/desktop/styles /usr/share/novae/
runuser -u novae-test -- bash <<'TEST'
set -Eeuo pipefail
export XDG_RUNTIME_DIR="$HOME/runtime" WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
install -d -m700 "$XDG_RUNTIME_DIR"
for desktop in openbox sway cosmic; do
    export XDG_CONFIG_HOME="$HOME/$desktop"
    install -d "$XDG_CONFIG_HOME"
    if [[ $desktop != cosmic ]]; then cp -a "branding/desktop/sessions/$desktop/." "$XDG_CONFIG_HOME/"; fi
    for mode in light dark; do
        python3 branding/desktop/theme-config.py "$XDG_CONFIG_HOME" "$desktop" "$mode"
    done
done
grep -qx true "$HOME/cosmic/cosmic/com.system76.CosmicTheme.Mode/v1/is_dark"
for variant in Dark Light; do
    theme="$HOME/cosmic/cosmic/com.system76.CosmicTheme.$variant/v2"
    grep -qx None "$theme/window_hint"
    grep -qx "\"Novae$variant\"" "$theme/name"
done
export XDG_CONFIG_HOME="$HOME/sway"
sway-headless --validate --config "$XDG_CONFIG_HOME/sway/config"
export XDG_CONFIG_HOME="$HOME/openbox" DISPLAY=:92
Xvfb "$DISPLAY" -screen 0 1280x720x24 -nolisten tcp & server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
for i in {1..50}; do xdpyinfo >/dev/null 2>&1 && break; sleep 0.1; done
xdpyinfo >/dev/null
rofi -rasi-validate "$HOME/openbox/novae/rofi.rasi"
openbox --config-file "$HOME/openbox/openbox/rc.xml" & wm=$!
sleep 2
kill -0 "$wm"
kill "$wm"
TEST

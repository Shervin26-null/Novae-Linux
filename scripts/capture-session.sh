#!/usr/bin/env bash
# Execute an actual desktop in a fresh Arch container. Never capture the host.
set -Eeuo pipefail
session=$1
if ((EUID == 0)); then
    [[ $PWD == /src && -d /frames && -f /.dockerenv ]] || exit 1
    case $session in
        plasma) extra=(plasma-desktop plasma-workspace dolphin aurorae plasma-nm kwin breeze breeze-icons plasma-integration qt6-wayland spectacle kscreen) ;;
        gnome) extra=(gnome-shell gnome-shell-extensions gnome-session mutter-devkit nautilus gnome-control-center gnome-settings-daemon) ;;
        cosmic) extra=(cosmic-session cosmic-theme-bundles cosmic-text-editor) ;;
        xfce) extra=(tigervnc xfce4-session xfce4-settings xfwm4 xfce4-panel xfdesktop thunar) ;;
        openbox) extra=(tigervnc openbox xwallpaper pcmanfm python-pyxdg tint2 dunst rofi picom) ;;
        sway) extra=(waybar wofi swaybg swayidle swaylock mako thunar) ;;
        *) exit 2 ;;
    esac
    pacman -Syu --noconfirm --needed --noprogressbar "${extra[@]}" python imagemagick \
        dbus dbus-glib ttf-dejavu noto-fonts adwaita-icon-theme xdg-terminal-exec qt6ct qt6-base qt6-svg \
        qt6-imageformats gcc make pkgconf mesa vulkan-swrast xorg-server-xvfb xorg-xdpyinfo \
        xorg-xprop xorg-xrandr xorg-xwayland xorg-xwininfo xdotool scrot grim sway swaybg webp-pixbuf-loader polkit-gnome network-manager-applet
    (cd work/nterm-package && sha256sum -c SHA256SUMS)
    pacman -U --noconfirm work/nterm-package/nterm-*.pkg.tar.zst
    install -Dm0644 branding/desktop/terminal/xdg-terminals.list /etc/xdg/xdg-terminals.list
    dbus-uuidgen --ensure
    mkdir -p /run/dbus
    dbus-daemon --system --fork
    # A container without logind has no seats. Let GNOME use its native
    # non-systemd session backend instead of requesting a nonexistent seat.
    rmdir /run/systemd/seats 2>/dev/null || true
    useradd -m novae
    if [[ -e /dev/dri/renderD128 ]]; then
        render_gid=$(stat -c '%g' /dev/dri/renderD128)
        render_group=$(getent group "$render_gid" | cut -d: -f1)
        if [[ -z $render_group ]]; then
            groupadd -g "$render_gid" host-render
            render_group=host-render
        fi
        usermod -aG "$render_group" novae
    fi
    sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
    locale-gen
    chown novae:novae /frames
    cp -a packages/novae-branding/payload/usr/. /usr/
    install -m755 /usr/bin/sway /usr/local/bin/sway-headless
    # Some compositor packages carry capabilities for a physical seat.
    for bin in kwin_wayland cosmic-comp gnome-shell; do
        if [[ -x /usr/bin/$bin ]]; then install -m755 "/usr/bin/$bin" "/usr/local/bin/$bin"; fi
    done
    cp -a packages/novae-welcome /tmp/welcome
    make -s -C /tmp/welcome -j2 install
    if [[ $session == openbox ]]; then
        cp -a packages/flamewall /tmp/flamewall
        make -s -C /tmp/flamewall -j2
        install -Dm755 /tmp/flamewall/flamewall-manager /usr/bin/flamewall-manager
        install -Dm644 /tmp/flamewall/flamewall-manager.desktop /usr/share/applications/flamewall-manager.desktop
        install -Dm644 /tmp/flamewall/flamewall-manager.svg /usr/share/icons/hicolor/scalable/apps/flamewall-manager.svg
    fi
    for mode in dark light; do
        output=novae-wallpaper.png
        if [[ $mode == light ]]; then output=novae-wallpaper-light.png; fi
        magick "branding/wallpapers/novae-wallpaper-$mode.webp" -strip "PNG24:/usr/share/backgrounds/novae/$output"
    done
    install -Dm644 /usr/share/backgrounds/novae/novae-wallpaper.png /usr/share/wallpapers/Novae/contents/images/1920x1080.png
    exec runuser -u novae -- dbus-run-session -- bash "$0" "$session"
fi

export HOME=/home/novae XDG_RUNTIME_DIR=/home/novae/.runtime XDG_CONFIG_HOME=/home/novae/.config
export LANG=en_US.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe NO_AT_BRIDGE=1
export XDG_CURRENT_DESKTOP=$session NOVAE_COLOR_SCHEME=dark
install -d -m700 "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME/Novae"
cp -a packages/novae-branding/payload/etc/skel/.config/. "$XDG_CONFIG_HOME/"
if [[ -d /usr/share/novae/sessions/$session ]]; then
    cp -a "/usr/share/novae/sessions/$session/." "$XDG_CONFIG_HOME/"
fi
if [[ $session == plasma ]]; then cp /usr/share/novae/plasma-defaults/* "$XDG_CONFIG_HOME/"; fi
/usr/lib/novae/theme-config.py "$XDG_CONFIG_HOME" "$session" dark
touch "$XDG_CONFIG_HOME/.novae-first-login-complete"
printf '[onboarding]\ncompleted=true\n' >"$XDG_CONFIG_HOME/Novae/Welcome.conf"
mkdir -p "$HOME"/{Desktop,Documents,Downloads,Music,Pictures,Projects,Videos}
cd "$HOME"
exec > >(tee /frames/session.log) 2>&1
start() { "$@" >"/frames/$(basename "$1").log" 2>&1 & }
if [[ $session == openbox || $session == xfce ]]; then
    # Keep one virtual 16:9 connector. Xvfb 26 can advertise a 1280x1024
    # CRTC for a 1600x900 framebuffer. Disable all remote display listeners.
    export DISPLAY=:90 XDG_SESSION_TYPE=x11
    start Xvnc "$DISPLAY" -geometry 1600x900 -depth 24 -rfbport -1 -rfbunixpath "$XDG_RUNTIME_DIR/display.vnc" -localhost -nolisten tcp -noreset
    for n in {1..60}; do xdpyinfo >/dev/null 2>&1 && break; sleep .1; done
    xdpyinfo >/dev/null || { cat /frames/Xvnc.log; exit 1; }
    xrandr --query
fi
if [[ $session == openbox || $session == xfce ]]; then
    if [[ $session == openbox ]]; then
        # The virtual display has no physical vblank source.
        sed -i 's/vsync = true/vsync = false/' "$XDG_CONFIG_HOME/openbox/picom.conf"
        start openbox-session
        sleep 4
        "$XDG_CONFIG_HOME/openbox/novae-wallpaper"
        xprop -root _XROOTPMAP_ID || true
        sleep 1
        scrot /frames/panel.png
        if [[ $(stat -c %s /frames/panel.png) -lt 80000 ]]; then
            # A headless server with no active output must use the X root.
            xwallpaper --no-randr --zoom /usr/share/backgrounds/novae/novae-wallpaper.png
            sleep 1
        fi
        start pcmanfm "$HOME"
        sleep 3
        scrot /frames/files.png
        xdotool mousemove 130 200 click 3
    else
        export XDG_CURRENT_DESKTOP=XFCE
        start xfwm4 --compositor=off
        sleep 1
        start xfsettingsd --no-daemon
        sleep 1
        start xfdesktop
        if [[ -f /etc/xdg/xfce4/panel/default.xml ]]; then
            install -Dm644 /etc/xdg/xfce4/panel/default.xml "$XDG_CONFIG_HOME/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
        fi
        start xfce4-panel
        sleep 5
        novae-theme dark
        xfconf-query -c xfce4-desktop -lv
        sleep 2
        scrot /frames/panel.png
        start thunar "$HOME"
        sleep 2
        window=$(xdotool search --onlyvisible --class Thunar | tail -1)
        if [[ -n $window ]]; then xdotool windowmove "$window" 320 162; fi
    fi
    sleep 4
    xwininfo -root -tree | head -55 || true
    scrot /frames/desktop.png
    if [[ $session == openbox ]]; then
        xdotool key Escape
        start flamewall-manager
        sleep 2
        scrot /frames/flamewall.png
        pkill -x -f '^flamewall-manager$' || true
    fi
    start novae-welcome
    sleep 3
    scrot /frames/welcome.png
    exit 0
fi
if [[ $session != plasma ]]; then
export XDG_SESSION_TYPE=wayland
printf 'output * mode 1600x900\ndefault_border none\nfor_window [app_id=".*"] fullscreen enable\n' >.host.conf
config=$HOME/.host.conf
if [[ $session == sway ]]; then config="$XDG_CONFIG_HOME/sway/config"; fi
start env WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 sway-headless -c "$config"
sleep 3
export SWAYSOCK=$(find "$XDG_RUNTIME_DIR" -name 'sway-ipc*.sock' -print -quit)
export WAYLAND_DISPLAY=$(find "$XDG_RUNTIME_DIR" -type s -name 'wayland-*' -printf '%f\n' | head -1)
parent=$WAYLAND_DISPLAY
test -n "$parent" || { cat /frames/env.log; exit 1; }
swaymsg output '*' mode 1600x900 || true
capture() { WAYLAND_DISPLAY="$parent" grim "/frames/$1.png"; }
child() {
  for n in {1..65}; do
    other=$(find "$XDG_RUNTIME_DIR" -type s -name 'wayland-*' ! -name "$parent" -printf '%f\n' | head -1)
    if [[ -n $other ]]; then export WAYLAND_DISPLAY=$other; return; fi
    sleep .2
  done
  tail -20 /frames/*.log || true
  exit 1
}
fi
case $session in
    sway)
        capture panel
        start wofi --show drun --allow-images --style "$HOME/.config/novae/wofi.css"
        sleep 2
        capture launcher
        pkill -x wofi || true
        start thunar "$HOME"
        sleep 2
        start nterm
        sleep 3
        capture files
        start wofi --show drun --allow-images --style "$HOME/.config/novae/wofi.css"
        ;;
    plasma)
        export XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6
        export QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1
        # Use KWin's native virtual framebuffer; Plasma does not need Sway.
        unset DISPLAY WAYLAND_DISPLAY QT_QPA_PLATFORMTHEME
        export QT_QPA_PLATFORM=wayland
        export KWIN_DISABLE_VULKAN=1
        kwin_help=$(kwin_wayland --help 2>&1 || true)
        grep -q -- '--virtual' <<<"$kwin_help" || {
            echo "ERROR: installed KWin does not support --virtual"
            exit 1
        }
        start kwin_wayland --virtual --socket wayland-kde --width 1600 --height 900
        compositor=$!
        for n in {1..100}; do
            [[ -S $XDG_RUNTIME_DIR/wayland-kde ]] && break
            kill -0 "$compositor" 2>/dev/null || { cat /frames/kwin_wayland.log; exit 1; }
            sleep .1
        done
        export WAYLAND_DISPLAY=wayland-kde
        dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_RUNTIME_DIR QT_QPA_PLATFORM KDE_FULL_SESSION KDE_SESSION_VERSION QT_QUICK_BACKEND
        kbuildsycoca6 --noincremental || true
        start plasmashell
        shell_pid=$!
        for n in {1..12}; do
            sleep 1
            kill -0 "$shell_pid" || { cat /frames/plasmashell.log; exit 1; }
            if timeout 4 plasma-apply-wallpaperimage /usr/share/backgrounds/novae/novae-wallpaper.png; then break; fi
        done
        sleep 4
        capture() {
            local png="/frames/$1.png"
            rm -f "$png"

            if ! timeout 20 spectacle -b -n -f -o "$png" \
                >"/frames/spectacle-$1.log" 2>&1; then
                cat "/frames/spectacle-$1.log"
                return 1
            fi

            if [[ ! -s "$png" ]] || [[ $(stat -c %s "$png") -le 80000 ]]; then
                echo "ERROR: Plasma screenshot is empty or too small: $png"
                cat "/frames/spectacle-$1.log"
                return 1
            fi
        }
        capture panel
        start dolphin "$HOME"
        ;;
    cosmic)
        export XDG_CURRENT_DESKTOP=COSMIC COSMIC_BACKEND=winit
        start cosmic-comp
        child
        start cosmic-notifications
        start cosmic-bg
        start cosmic-panel
        sleep 6
        capture panel
        start cosmic-files
        ;;
    gnome)
        export XDG_CURRENT_DESKTOP=GNOME GSETTINGS_BACKEND=keyfile
        gsettings set org.gnome.desktop.interface color-scheme prefer-dark
        gsettings set org.gnome.desktop.background picture-uri-dark file:///usr/share/backgrounds/novae/novae-wallpaper-dark.webp
        gsettings set org.gnome.desktop.background picture-uri file:///usr/share/backgrounds/novae/novae-wallpaper-dark.webp
        # Shell's native screenshot API captures the entire virtual monitor.
        # This temporary extension exists only in this container's fresh home.
        ext="$HOME/.local/share/gnome-shell/extensions/capture@novae.test"
        mkdir -p "$ext"
        major=$(gnome-shell --version | awk '{print int($NF)}')
        printf '{"uuid":"capture@novae.test","name":"Capture","description":"CI capture","shell-version":["%s"]}\n' "$major" >"$ext/metadata.json"
        cp /src/scripts/capture-gnome.js "$ext/extension.js"
        gsettings set org.gnome.shell enabled-extensions "['capture@novae.test', 'user-theme@gnome-shell-extensions.gcampax.github.com']"
        gsettings set org.gnome.shell.extensions.user-theme name NovaeDark || true
        gsettings set org.gnome.shell welcome-dialog-last-shown-version "99.0" || true
        dbus-update-activation-environment GSETTINGS_BACKEND XDG_CURRENT_DESKTOP XDG_RUNTIME_DIR
        start gnome-shell --headless --virtual-monitor 1600x900 --wayland-display wayland-novae
        child
        dbus-update-activation-environment WAYLAND_DISPLAY
        capture() {
            touch "/frames/$1.request"
            for n in {1..50}; do
                [[ ! -e /frames/$1.request && -s /frames/$1.png ]] && return 0
                sleep .2
            done
            tail -40 /frames/gnome-shell.log
            return 1
        }
        sleep 8
        capture overview
        start nautilus "$HOME"
        ;;
esac
sleep 5
capture desktop
if [[ -n ${SWAYSOCK:-} ]]; then swaymsg -t get_tree > /frames/tree.log || true; fi
start novae-welcome
sleep 3
capture welcome

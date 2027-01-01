#!/usr/bin/env bash
# Execute an actual desktop in a fresh Arch container. Never capture the host.
set -Eeuo pipefail
session=$1
if ((EUID == 0)); then
    [[ $PWD == /src && -d /frames && -f /.dockerenv ]] || exit 1
    case $session in
        plasma) extra=(plasma-desktop plasma-workspace dolphin aurorae plasma-nm kwin) ;;
        gnome) extra=(gnome-shell gnome-shell-extensions mutter-devkit nautilus gnome-control-center gnome-settings-daemon) ;;
        cosmic) extra=(cosmic-session cosmic-theme-bundles cosmic-terminal cosmic-text-editor) ;;
        xfce) extra=(xfce4-session xfce4-settings xfwm4 xfce4-panel xfdesktop thunar xfce4-terminal) ;;
        openbox) extra=(openbox xwallpaper pcmanfm python-pyxdg tint2 dunst rofi picom) ;;
        sway) extra=(waybar wofi swaybg swayidle swaylock foot mako thunar) ;;
        *) exit 2 ;;
    esac
    pacman -Syu --noconfirm --needed --noprogressbar "${extra[@]}" python imagemagick \
        dbus dbus-glib ttf-dejavu noto-fonts adwaita-icon-theme kitty qt6ct qt6-base qt6-svg \
        qt6-imageformats gcc make pkgconf mesa vulkan-swrast xorg-server-xvfb xorg-xdpyinfo \
        xorg-xprop xorg-xrandr xorg-xwayland xorg-xwininfo xdotool scrot grim sway webp-pixbuf-loader
    dbus-uuidgen --ensure
    mkdir -p /run/dbus
    dbus-daemon --system --fork
    useradd -m novae
    chown novae:novae /frames
    cp -a packages/novae-branding/payload/usr/. /usr/
    install -m755 /usr/bin/sway /usr/local/bin/sway-headless
    # Some compositor packages carry capabilities for a physical seat.
    for bin in kwin_wayland cosmic-comp gnome-shell; do
        if [[ -x /usr/bin/$bin ]]; then install -m755 "/usr/bin/$bin" "/usr/local/bin/$bin"; fi
    done
    cp -a packages/novae-welcome /tmp/welcome
    make -s -C /tmp/welcome -j2 install
    for mode in dark light; do
        output=novae-wallpaper.png
        if [[ $mode == light ]]; then output=novae-wallpaper-light.png; fi
        magick "branding/wallpapers/novae-wallpaper-$mode.webp" -strip "PNG24:/usr/share/backgrounds/novae/$output"
    done
    install -Dm644 /usr/share/backgrounds/novae/novae-wallpaper.png /usr/share/wallpapers/Novae/contents/images/1920x1080.png
    exec runuser -u novae -- dbus-run-session -- bash "$0" "$session"
fi

export HOME=/home/novae XDG_RUNTIME_DIR=/home/novae/run XDG_CONFIG_HOME=/home/novae/.config
export LANG=C.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe NO_AT_BRIDGE=1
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
    export DISPLAY=:90 XDG_SESSION_TYPE=x11
    start Xvfb "$DISPLAY" -screen 0 1600x900x24 -nolisten tcp
    for n in {1..50}; do xdpyinfo >/dev/null 2>&1 && break; sleep .1; done
    if [[ $session == openbox ]]; then
        start openbox-session
        sleep 4
        start pcmanfm "$HOME"
        sleep 3
        scrot /frames/files.png
        xdotool mousemove 130 200 click 3
    else
        export XDG_CURRENT_DESKTOP=XFCE
        start xfwm4 --compositor=off
        start xfsettingsd --no-daemon
        start xfdesktop
        if [[ -f /etc/xdg/xfce4/panel/default.xml ]]; then
            install -Dm644 /etc/xdg/xfce4/panel/default.xml "$XDG_CONFIG_HOME/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
        fi
        start xfce4-panel
        sleep 5
        novae-theme dark
        start thunar "$HOME"
    fi
    sleep 4
    xwininfo -root -tree | head -55 || true
    scrot /frames/desktop.png
    exit 0
fi
export XDG_SESSION_TYPE=wayland
printf 'output * mode 1600x900\ndefault_border none\nfor_window [app_id=".*"] fullscreen enable\n' >host.conf
config=$HOME/host.conf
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
case $session in
    sway)
        start thunar "$HOME"
        sleep 2
        start foot
        sleep 3
        capture files
        start wofi --show drun --allow-images --style "$HOME/.config/novae/wofi.css"
        ;;
    plasma)
        export XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 QT_QPA_PLATFORM=wayland
        start kwin_wayland --wayland-display "$parent" --socket wayland-kde --width 1600 --height 900
        child
        start plasmashell
        sleep 7
        plasma-apply-wallpaperimage /usr/share/backgrounds/novae/novae-wallpaper-dark.webp || true
        sleep 2
        capture panel
        start dolphin "$HOME"
        ;;
    cosmic)
        export XDG_CURRENT_DESKTOP=COSMIC COSMIC_BACKEND=winit
        start cosmic-comp
        child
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
        start gnome-shell --devkit --wayland-display wayland-novae
        child
        sleep 8
        capture overview
        start nautilus "$HOME"
        ;;
esac
sleep 5
capture desktop
swaymsg -t get_tree | head -60 || true
start novae-welcome
sleep 3
capture welcome

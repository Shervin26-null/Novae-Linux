# Desktop installation and appearance

The live desktop is KDE Plasma. Connect to the network before starting Calamares. The installer extracts the read-only Novae filesystem, updates it and downloads missing packages for one selected desktop. SDDM stays enabled. Plasma users retain the existing session packages. Other profiles remove those packages after installation of the alternative session.

Use `novae-theme light` or `novae-theme dark`. New accounts start with NovaeDark. The selector updates specific GTK and Qt keys while preserving unrelated settings. The files under `~/.config/novae/` are generated. Keep personal bindings in the session configuration.

| Desktop | Defaults |
| --- | --- |
| KDE Plasma | Novae global themes, Aurorae, application colors and wallpaper |
| GNOME | GTK, GNOME Shell user theme and both wallpaper settings |
| COSMIC | Native NovaeDark and NovaeLight theme and builder records, separate zoomed wallpapers and manual mode selection |
| Xfce | Xfwm4, Thunar, panel, power management and notifications |
| Openbox | Tint2, Rofi, Dunst, Picom, PCManFM, Xwallpaper and right-click menu |
| Sway | Waybar, Wofi, Mako, Thunar, Swaybg, Swayidle and Swaylock |

Both window managers include a network tray and a Polkit agent.

| Keys | Action |
| --- | --- |
| Super + Space | Find an application |
| Super + Enter | Open nterm |
| Super + E | Browse files |
| Super + L | Lock |
| Super + Q | Close focused window |
| Super + number | Change workspace |
| Super + Shift + number | Send a window to a workspace |
| Super + Shift + D or Y | Choose dark or light colors |
| Super + Shift + E | Confirm logout |

On Sway use Super + R to resize and Escape to leave resize mode. Print copies a selected region to the clipboard. On Openbox use Super + left or right arrow to snap a window and right-click the desktop for applications and appearance.

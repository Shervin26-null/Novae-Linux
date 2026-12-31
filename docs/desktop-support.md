# Novae desktop installation and theming

Novae's ISO intentionally ships one desktop: KDE Plasma. Calamares presents a required, single-choice desktop step and installs the chosen environment from the configured Arch repositories. The live image does not contain second copies of GNOME, COSMIC, Xfce, Openbox, or Sway.

## Desktop choices

| Installer choice | Installed session | Novae integration |
|---|---|---|
| KDE Plasma | Plasma desktop and core utilities | NovaeDark/NovaeLight Plasma color schemes, Plasma desktop themes, Aurorae decorations, Qt6ct, Kitty, wallpaper |
| GNOME | GNOME Shell, session, Control Center, Files, Terminal, Tweaks and Software | Novae GTK 3/4 themes, GNOME Shell CSS, user-theme extension, GSettings dark/light mode and wallpaper |
| COSMIC | COSMIC session and its core components, plus Terminal, Text Editor and Store | COSMIC dark/light mode, Novae accent/background/text builder colors and wallpaper config, Novae GTK theme for GTK apps, Qt6ct for Qt apps |
| Xfce | Xfce session, panel, desktop, settings and Thunar | Novae GTK theme, Xfconf wallpaper and GTK theme settings, Qt6ct |
| Openbox | Openbox, tint2, Rofi, PCManFM, LXAppearance and feh | Novae Openbox window decorations, tint2/Rofi colors, GTK theme, wallpaper and first-login autostart |
| Sway | Sway, Waybar, Wofi, foot, swaybg, swaylock and portal support | Novae Sway output/window colors, wallpaper, GTK theme and Qt6ct |

SDDM is enabled for every choice. Novae does not enable greetd, and GNOME's GDM is not installed or enabled; SDDM remains the active display manager.

## Installer transaction

1. Boot the KDE Plasma live ISO and connect to the network.
2. Start **Install Novae Linux**.
3. Choose exactly one desktop in the **Desktop** page.
4. Continue through partitioning and user creation.
5. Calamares extracts the single Archiso SquashFS system, removes the live Plasma session packages from the target copy, and uses the `packages` job with pacman to synchronize the target package set, refresh the target package database, and install the selected profile.
6. The target setup job records the selected desktop and enables SDDM and NetworkManager. The final installer checks still verify the Novae kernel, GRUB, SDDM, and installed Novae applications.

An internet connection is required to download the selected desktop and its dependencies. The live system remains KDE Plasma throughout; the target receives only the desktop selected in Calamares. No second OS image or desktop SquashFS is embedded.

## Appearance controls

The first-login autostart runs `novae-first-login`, which applies NovaeDark once. Switch appearance later with:

```bash
novae-theme dark
novae-theme light
```

The helper is intentionally not linked against KDE libraries. It configures GTK 3/4, Qt6ct, Kitty, and the active desktop's supported settings interface. Plasma-specific commands are optional adapters, not runtime requirements. Plasma-only `kdeglobals`, `plasmarc` and `kwinrc` defaults are applied by the target setup script only when KDE Plasma was selected; other users do not inherit KDE configuration files.

- **GNOME:** GTK theme, shell user-theme extension, color-scheme preference and desktop wallpaper are set through GSettings. The extension is used only when installed and enabled.
- **COSMIC:** the `is_dark` mode setting is written, and installed COSMIC Background defaults are copied to the user config and pointed at the selected Novae wallpaper. COSMIC Settings remains available for further component-level customization.
- **Xfce:** GTK theme and wallpaper are applied through Xfconf.
- **Openbox:** feh sets the wallpaper; tint2 and Rofi receive Novae color presets and are started from the user's Openbox autostart file.
- **Sway:** a Novae config drop-in sets the wallpaper and focused/unfocused window colors. It is included from the user's Sway config.
- **KDE Plasma:** the Novae color scheme and wallpaper are applied with Plasma's command-line helpers when those helpers are present.

The Novae Drivers and DevTools applications are standalone Qt 6 Widgets applications with their own Novae palettes and do not link to KDE Frameworks. Qt6ct supplies the cross-desktop Qt palette. Novae Welcome detects the active desktop and opens its native settings application (or the relevant lightweight settings tool) rather than assuming System Settings or Discover exists.

## Package and source ownership

- `branding/calamares/config/modules/packagechooser.conf` is the canonical desktop list.
- `branding/calamares/config/modules/packages.conf` enables the pacman package backend and database refresh.
- `branding/calamares/config/modules/desktop-setup.conf` runs the target desktop setup after package installation.
- `branding/desktop/` contains the cross-desktop theme helper, target setup script, GTK themes and GNOME Shell CSS.
- `branding/wallpapers/` contains the original wallpaper and derived dark/light variants. The supplied original artwork is retained unchanged.
- `scripts/sync-branding.sh` propagates canonical assets into the `novae-branding` and `novae-calamares` package payloads.

After changing canonical branding or Calamares configuration, run:

```bash
bash scripts/sync-branding.sh
bash scripts/validate.sh
```

Static checks do not replace package builds, a real online Calamares transaction, or a first boot in each session. See [VALIDATION.md](../VALIDATION.md) for the recorded test status.

## Desktop-independent Novae applications

Novae Welcome, Drivers, and DevTools are native Qt 6 applications. They do not link to KDE Frameworks and do not require Plasma services, KWin, Discover, or System Settings to start. Their shared `desktop.hpp` adapters use the freedesktop session variables (`XDG_CURRENT_DESKTOP`, `XDG_SESSION_DESKTOP`, and `DESKTOP_SESSION`) to identify KDE Plasma, GNOME, COSMIC, Xfce, Openbox, and Sway without making those desktops runtime dependencies.

- **Welcome** routes its Settings action to the active desktop's own settings utility and chooses a software center appropriate to the active session. It checks that an executable exists before trying to launch it and gives a useful fallback message when the desktop does not ship a graphical settings or software application.
- **Drivers** and **DevTools** use the shared Novae Qt palette and respect the explicit `NOVAE_COLOR_SCHEME=dark|light` override generated by Novae's theme integration. They do not test for KDE before displaying their UI.
- The desktop-neutral integration helpers are packaged with each application. Unit tests cover the six desktop identifiers, session-variable fallback, and both Novae color-scheme overrides. Package source hashes and `.SRCINFO` are kept synchronized.

To test the applications on an Arch build host, run `make check` in each of `packages/novae-welcome`, `packages/novae-drivers`, and `packages/novae-devtools`. These checks compile the Qt applications and run offscreen UI/unit tests. The repository's `scripts/validate.sh` additionally checks source manifests and desktop routing without requiring a Qt SDK. A successful static validation on a host without Qt is not a substitute for the compiled package checks.

<div align="center">

<img src="branding/logos/novae-linux.png" alt="Novae Linux" width="180">

# Novae Linux

**Dream · Build · Explore**

A multi-desktop Arch-based distribution with a KDE Plasma live ISO, downloadable desktop choices, custom Novae branding, and a Calamares installer.

[Build workflow](.github/workflows/build-iso.yml) · [Welcome](#novae-welcome) · [Flamewall](#flamewall) · [Drivers](#novae-drivers) · [DevTools](#novae-devtools) · [Novae kernel](kernel/README.md) · [Validation](scripts/validate.sh) · [Agent instructions](AGENTS.md)

</div>

---

## Project status

**Development / integration stage.** This repository contains the distribution source, packaging recipes, desktop themes, artwork, live profile, Calamares integration, and CI build scripts. A successful CI build, VM boot, full installation, and installed-system first boot are required before any release is described as production-ready.

| Item | Value |
|---|---|
| Distribution | Novae Linux |
| System ID | `novae` |
| Version | `0.1` |
| Release model | Rolling |
| Build system | Archiso |
| Kernel | Linux 7.4.0 · `linux-novae` · x86-64 |
| Build container | `archlinux:latest` |
| Live desktop | KDE Plasma |
| Installable desktops | KDE Plasma, GNOME, COSMIC, Xfce, Openbox, Sway |
| Display manager | SDDM |
| Installer | Calamares |
| Default theme | NovaeDark |
| Package manager | pacman |

Novae Linux uses Arch Linux packages and pacman internally. It is an independently branded distribution, not an independent package ecosystem.

## Features

- Source-built x86-64 kernel with Intel and AMD KVM, matching module headers, firmware and CPU microcode.
- KDE Plasma-only live desktop profile; alternative desktops are downloaded during installation.
- Calamares desktop selection for KDE Plasma, GNOME, COSMIC, Xfce, Openbox and Sway. The target receives only the selected desktop package set; SDDM remains the display manager.
- Shared NovaeDark/NovaeLight GTK and Qt appearance, desktop-aware wallpaper setup, COSMIC mode/background integration, Xfce wallpaper settings, Openbox tint2/Rofi presets, and Sway configuration.
- NovaeDark and NovaeLight theme source, including color schemes, Plasma desktop-theme assets, Aurorae window decorations, and Plasma Look-and-Feel metadata.
- Custom GRUB theme, Plymouth theme, SDDM theme, wallpaper, logos, and application icon assets.
- nterm, the native Novae terminal built from Kitty with NovaeDark and NovaeLight.
- Fastfetch Novae logo and system identity configuration.
- A native Qt 6 welcome application with first-run onboarding, system overview, update discovery and help links.
- A native Qt 6 developer tool installer with 155 packages and eight starter kits.
- Separate `novae-release`, `novae-branding`, and `novae-calamares` package recipes.
- Calamares branding, slideshow, settings, and module configuration.
- GitHub Actions pipeline for Archiso builds and tagged releases and checksums.

## Repository layout

```text
.github/workflows/       GitHub Actions build
AGENTS.md                Contributor and coding-agent rules
branding/                GRUB, SDDM, Plymouth, Calamares, multi-desktop themes, logos, wallpapers
branding/desktop/        GTK, GNOME Shell, COSMIC, Xfce, Openbox and Sway integration
fastfetch/               Fastfetch configuration and Novae logo
kernel/                  Linux source recipe, configuration, firmware and tests
packages/nterm/          Terminal source patch, package recipe, launcher and themes
packages/                Release, branding, Drivers, DevTools, Welcome and installer packages
profile/                 Archiso boot profile and shared image setup
overlay/                 Live session and Calamares target preparation
docs/                    Desktop installation, theming and validation guides
scripts/                 CI build, branding sync, GRUB patch, validation
themes/NovaeDark/         Plasma, Aurorae, Look-and-Feel, color scheme
themes/NovaeLight/        Plasma, Aurorae, Look-and-Feel, color scheme
```

## nterm

Search for **nterm** in the application launcher or run `nterm`. On Sway and Openbox, press **Super + Enter**. The live session and all six installation choices share the same terminal package.

Edit `~/.config/nterm/nterm.conf` for personal settings. Leave `include current-theme.conf` in place to follow the desktop palette. Use `nterm-theme light` or `nterm-theme dark` to change only the terminal. Reload with **Ctrl + Shift + F5** or open a new window.

On first launch with no nterm configuration, nterm imports regular files from an existing Kitty profile under the same XDG config root. The old files stay in place. A fresh profile starts with NovaeDark. Set `NTERM_CONFIG_DIRECTORY` for an isolated profile. nterm retains `xterm-kitty` for terminal compatibility.

The [package recipe](packages/nterm/PKGBUILD) pins the [Kitty source release](https://github.com/kovidgoyal/kitty) by SHA-256. The **Package nterm** workflow builds the native binary, installs it in an Arch container, and tests both palettes on a virtual display.

## Live installer

The ISO boots into KDE Plasma only. Boot the ISO and choose **Install Novae Linux** in the application launcher. In Calamares, select one desktop: KDE Plasma, GNOME, COSMIC, Xfce, Openbox, or Sway. The installer refreshes the target package database, installs updates and downloads missing packages. Choosing Plasma reuses the live packages. Other choices remove the live Plasma session after the replacement has installed. The other desktop environments are not embedded in the ISO. An internet connection is required for this desktop installation step. SDDM remains the login manager for every choice. For the package sets and desktop-specific behavior, see [Desktop installation and theming](docs/desktop-support.md). The live desktop signs in automatically. Use the same credentials for the lock screen and the installer authorization prompt.

| Live username | Live password |
|---|---|
| `novae` | `novae` |

These credentials are public and belong only to the live session. Calamares asks you to create an account and choose a password for the installation. Test on a disposable disk first. Partitioning can erase data.

## Build through GitHub Actions

Push to `main` or select **Actions → Build Novae Linux ISO → Run workflow**. The workflow starts a dedicated kernel job in `archlinux:latest`. It builds the packages, tests the headers with a small external module and boots the kernel in QEMU. The ISO job downloads the packages from that same run, checks the hashes, and assembles one Archiso filesystem. The first job compiles thousands of drivers and may take much longer than the desktop build. The build log reports both the shared filesystem size and the ISO size in bytes.

The build also creates and tests the standalone Novae Welcome package alongside DevTools before the ISO job consumes both packages. The live ISO package list intentionally contains KDE Plasma only; GNOME, COSMIC, Xfce, Openbox and Sway are installer-time downloads. A successful publication creates a [tagged release](https://github.com/Shervin26-null/Novae-Linux/releases) with the ZIP volumes and `SHA256SUMS`. Keep all volumes together, verify them with `sha256sum -c SHA256SUMS` and open the final `.zip` with a split-ZIP capable extractor such as 7-Zip. Extract the ISO before writing it to a USB drive.

## Novae Welcome

Novae Welcome is the first-run guide for every supported Novae desktop. It selects the appropriate native settings application for the active session and follows the project’s NovaeDark/NovaeLight purple-accented visual language and provides four focused areas: an overview with useful starting actions, a live system summary, a read-only package update check, and links to documentation and community resources. The application opens automatically once for each user on their first login; it remains available from the application launcher as **Novae Welcome** or with `novae-welcome`.

The update check runs `pacman -Qu` only. It never installs or upgrades packages. Use the software center available in the selected desktop to review and apply updates. The application links to the active desktop settings application, a detected software center and Novae DevTools when those applications are installed.

| NovaeDark · Overview | NovaeLight · Help |
|---|---|
| ![Welcome overview](docs/welcome-dark.png) | ![Help and community](docs/welcome-light.png) |

## Flamewall

Open **Flamewall Manager** from the app menu or **Welcome → System**. Select **Check status** to authenticate. Review rules by number, add incoming or outgoing TCP and UDP rules, restrict the remote address, or enable and disable protection. Removing a numbered rule affects that entry alone. IPv4 and IPv6 may have separate entries.

The package ships with protection disabled. Allow the port you use for remote access before enabling protection. The installed system starts the service at boot and respects your saved choice. Live session changes disappear after reboot.

```sh
flamewall --help
sudo flamewall status numbered
sudo flamewall --dry-run allow 443/tcp
```

The CLI adapts [UFW](https://launchpad.net/ufw) 0.36.2 under GPL-3.0-only. The package uses `/etc/flamewall`, `/etc/default/flamewall`, `/usr/lib/flamewall`, and `flamewall.service`. It conflicts with UFW because they manage the same netfilter chains. Existing UFW rules are not imported.

## Novae Drivers

Open **Novae Drivers** from the application menu or run `novae-drivers`. The native C++26 and Qt 6 application scans locally on launch. Use **Ctrl+R** after connecting a device. **Ctrl+K** searches the current group.

| Group | Meaning |
| --- | --- |
| Mandatory | A core graphics component is missing or a controller needs attention. An unbound device may require a manual check. |
| Optional | Additional capabilities, including Vulkan, vendor firmware, supported NVIDIA driver changes and lighting tools. |
| Not needed | An active kernel driver, an installed package or an unsuitable alternative. |

**Review & install** lists the selected packages once. The active desktop polkit agent handles authorization. Review pacman’s proposed changes before confirming. The transaction can upgrade the entire system. Reboot after changing a kernel driver or firmware and rescan. Live session installations are temporary.

![Novae Drivers with a simulated desktop inventory](docs/drivers.png)

The [hardware guide](packages/novae-drivers/README.md) explains detection limits and offline tests. To build just the package, select **Actions → Build Novae Drivers → Run workflow**. The ISO workflow also builds and verifies the package independently of the kernel.

## Novae DevTools

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/devtools-dark.png">
  <img src="docs/devtools-light.png" alt="Novae DevTools showing the LLVM kit and installed versions of GCC and Python">
</picture>

Open **Development → Novae DevTools** from the application menu or run `novae-devtools`. Browse 155 tools across 10 categories. Press **Ctrl+K** to find a language, a package name or a task. Select individual tools or use the C/C++, LLVM, Python, Web, Java, Rust, Zig and Qt starter kits. Overlapping kits share one selection. **Ctrl+R** refreshes installed versions.

**Review & install** lists the packages before the active desktop polkit agent asks for administrator authentication. Read pacman’s transaction summary before confirming. The transaction runs `pacman -Syu --needed`, so it can also upgrade unrelated software. Downloading tools requires a network connection. In the live session these changes are temporary. Calamares installs the store itself offline with the rest of the system.

### Get the package without building an ISO

Select **Actions → Build Novae DevTools → Run workflow** and download the resulting `novae-devtools` artifact. The ISO workflow produces the same artifact before assembling the shared filesystem. Extract the artifact and run these commands from its directory on an up-to-date x86-64 Novae installation.

```bash
sha256sum -c SHA256SUMS
sudo pacman -U ./novae-devtools-*.pkg.tar.zst
novae-devtools
```

The [package directory](packages/novae-devtools) contains the C++26 sources, Qt Widgets interface, catalog, desktop launcher, icon, polkit policy, tests and packaging files. The GUI reads installed versions with pacman. Only the small installation helper runs with elevated permissions. It accepts known package IDs from the [compiled catalog](packages/novae-devtools/catalog.hpp). It rejects arbitrary package names, options and file paths. The active desktop polkit agent handles credentials.

## Novae kernel

The live session and the installed system use the same `linux-novae` package. The build also installs `linux-novae-headers` and `linux-novae-firmware`. The firmware package pulls in vendor files through pacman, including Intel and AMD microcode. Both VM host drivers are modules. KVM requires compatible hardware and virtualization enabled in the machine’s firmware.

The [kernel guide](kernel/README.md) covers driver selection, the configuration checks and upgrades. Each kernel job publishes a separate Actions artifact with the three pacman packages, resolved kernel configuration and checksums. Novae currently has no public package repository for kernel updates. Maintainers need to advance the source pin and users need to install new kernel packages together.

## One filesystem for live use and base installation

Novae uses its own overlay-based build approach. It stages its own packages, desktop, kernel presets and installer files. The [Calamares source](branding/calamares/config/modules/unpackfs.conf) uses the Novae directory on the boot medium.

1. `scripts/stage-profile.sh` combines the releng boot templates, `profile/airootfs` and `overlay/`. Archiso creates one `novae/x86_64/airootfs.sfs` with Zstandard level 15 and 1 MiB blocks.
2. On live boot, a systemd service creates the temporary account and SDDM autologin in the writable layer. The installation source remains read-only.
3. Calamares unpacks `/run/archiso/bootmnt/novae/x86_64/airootfs.sfs` onto the selected disk. Keep the installation medium connected throughout.
4. A chrooted job removes live services, installer authorization and live-only packages. It restores `/boot/vmlinuz-linux-novae` from `/usr/lib/modules`, selects a disk boot preset and initializes a fresh pacman keyring from local keys.
5. Calamares creates the account, configures storage and generates the target initramfs and GRUB menu. A final check runs before unmounting the target.

The base system is extracted from the bundled contents; the selected desktop is downloaded during installation. The build needs network access, as do later updates. See [validation status](VALIDATION.md) for what has been tested.

## System logo

The 1∶1 transparent [Novae logo](branding/logos/novae-linux.png) supplies 11 hicolor sizes from 16 to 512 pixels. The release package links `/etc/os-release` and `/etc/lsb-release` to Novae metadata. The freedesktop `LOGO` key selects the icon name `novae-linux`. The LSB file also includes the optional Novae extension `DISTRIB_LOGO`.

KDE’s **About this System** module comes from `kinfocenter`. Its system-wide `/etc/xdg/kcm-about-distrorc` points directly to the 256-pixel icon. SDDM and Calamares use the same artwork.

## Artwork

- `branding/wallpapers/novae-wallpaper.webp` — desktop wallpaper.
- `branding/grub/novae-grub-background.webp` — GRUB background, also reused by the boot splash/login identity where configured.
- `branding/previews/index.html` — offline gallery of high-resolution SVG previews for visual QA. The original SVG artwork remains editable.

The supplied wallpaper and GRUB background are retained byte-for-byte. Update canonical artwork sources and run `scripts/sync-branding.sh` to propagate package payload copies.

## GRUB boot menu

![Rendered preview of the UEFI live menu](branding/previews/grub-live.png)

The [live GRUB configuration](branding/grub/grub.cfg) controls the display. The staging script inserts it into the Archiso template so that device discovery, boot arguments and accessibility shortcuts stay intact. The BIOS live path still uses Syslinux.

The live UEFI menu and [installed GRUB menu](branding/previews/grub-installed.png) use the same [theme](branding/grub/theme.txt). `scripts/sync-branding.sh` builds the selection, rows and footer from [controls.sh](branding/grub/controls.sh). GitHub Actions converts DejaVu Sans to GRUB fonts and uses the same background PNG as Plymouth. Both previews show representative entries. Firmware, installed operating systems and generated fonts can affect the final display.

## Validation

Run the source checks from the repository root with Bash, Python 3 and PyYAML. Regenerating the icon sizes also requires ImageMagick 7.

```bash
bash scripts/validate.sh
```

The validation script checks project structure, shell syntax, YAML/config parsing, package metadata, references, SVG parsing, and Calamares source configuration. The additional `VALIDATION.md` records checks performed for this archive.

## Release gates

Do not describe a release as production-ready until all of these are recorded as passed:

- GitHub Actions build completes and produces an ISO.
- ISO checksum verifies.
- ISO boots in a VM using UEFI and BIOS where supported.
- Live KDE Plasma session starts and Novae branding is present.
- Calamares completes an installation from the shared read-only filesystem without network access.
- Installed system boots and retains NovaeDark, SDDM, GRUB, Plymouth, nterm, Fastfetch, and wallpaper defaults.
- Package upgrade testing confirms Novae-owned files remain managed by Novae packages and upstream upgrades do not silently erase branding.

## Contributing

Read [AGENTS.md](AGENTS.md) before making changes. Preserve existing source directories and package payloads. Prefer editing canonical source files and running the repository synchronization scripts over manually editing duplicated generated copies.

## License

See [LICENSE](LICENSE). Third-party software, fonts, and externally sourced artwork remain subject to their respective licenses.

Novae Welcome, Drivers, and DevTools are desktop-independent Qt 6 applications for KDE Plasma, GNOME, COSMIC, Xfce, Openbox, and Sway; they do not require KDE Frameworks. See [desktop support](docs/desktop-support.md) for session detection and build/test instructions.

<div align="center">

<img src="branding/logos/novae-linux.png" alt="Novae Linux" width="180">

# Novae Linux

**Dream · Build · Explore**

A KDE Plasma desktop distribution with a custom visual identity, Archiso-based live media, and an offline-first Calamares installation design.

[Build workflow](.github/workflows/build-iso.yml) · [Validation](scripts/validate.sh) · [Agent instructions](AGENTS.md)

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
| Build container | `archlinux:latest` |
| Desktop | KDE Plasma |
| Display manager | SDDM |
| Installer | Calamares |
| Default theme | NovaeDark |
| Package manager | pacman |

Novae Linux uses Arch Linux packages and pacman internally. It is an independently branded distribution, not an independent package ecosystem.

## Features

- KDE Plasma live desktop profile.
- NovaeDark and NovaeLight theme source, including color schemes, Plasma desktop-theme assets, Aurorae window decorations, and Plasma Look-and-Feel metadata.
- Custom GRUB theme, Plymouth theme, SDDM theme, wallpaper, logos, and application icon assets.
- Kitty themes NovaeDark and NovaeLight, with a theme-switching helper.
- Fastfetch Novae logo and system identity configuration.
- Separate `novae-release`, `novae-branding`, and `novae-calamares` package recipes.
- Calamares branding, slideshow, settings, and module configuration.
- GitHub Actions pipeline for Archiso builds and tagged releases and checksums.

## Repository layout

```text
.github/workflows/       GitHub Actions build
AGENTS.md                Contributor and coding-agent rules
branding/                GRUB, SDDM, Plymouth, Calamares, logos, wallpapers
fastfetch/               Fastfetch configuration and Novae logo
kitty/                   Kitty themes and theme switcher
packages/                Novae release, branding, and installer packages
profile/                 Archiso boot profile and shared image setup
overlay/                 Live session and Calamares target preparation
scripts/                 CI build, branding sync, GRUB patch, validation
themes/NovaeDark/         Plasma, Aurorae, Look-and-Feel, color scheme
themes/NovaeLight/        Plasma, Aurorae, Look-and-Feel, color scheme
```

## Live installer

Boot the ISO and choose **Install Novae Linux** in the application launcher. The live desktop signs in automatically. Use the same credentials for the lock screen and the installer authorization prompt.

| Live username | Live password |
|---|---|
| `novae` | `novae` |

These credentials are public and belong only to the live session. Calamares asks you to create an account and choose a password for the installation. Test on a disposable disk first. Partitioning can erase data.

## Build through GitHub Actions

Push to `main` or select **Actions → Build Novae Linux ISO → Run workflow**. The workflow launches `archlinux:latest`, builds the packages, assembles one Archiso filesystem, and checks its contents. The build log reports both the shared filesystem size and the ISO size in bytes.

A successful publication creates a [tagged release](https://github.com/Shervin26-null/Novae-Linux/releases) with the ZIP volumes and `SHA256SUMS`. Keep all volumes together, verify them with `sha256sum -c SHA256SUMS` and open the final `.zip` with a split-ZIP capable extractor such as 7-Zip. Extract the ISO before writing it to a USB drive.

## One filesystem for live use and offline installation

The design follows [Pers-OS’s overlay approach](https://github.com/PersOS-Projects/Pers-OS/blob/main/build.sh). Novae stages its own packages, desktop, kernel presets and installer files. The [Calamares source](branding/calamares/config/modules/unpackfs.conf) uses the Novae directory on the boot medium.

1. `scripts/stage-profile.sh` combines the releng boot templates, `profile/airootfs` and `overlay/`. Archiso creates one `novae/x86_64/airootfs.sfs` with Zstandard level 15 and 1 MiB blocks.
2. On live boot, a systemd service creates the temporary account and SDDM autologin in the writable layer. The installation source remains read-only.
3. Calamares unpacks `/run/archiso/bootmnt/novae/x86_64/airootfs.sfs` onto the selected disk. Keep the installation medium connected throughout.
4. A chrooted job removes live services, installer authorization and live-only packages. It restores the packaged kernel from `/usr/lib/modules`, selects a disk boot preset and initializes a fresh pacman keyring from local keys.
5. Calamares creates the account, configures storage and generates the target initramfs and GRUB menu. A final check runs before unmounting the target.

The system can be installed from the bundled contents. The build needs network access, as do later updates. See [validation status](VALIDATION.md) for what has been tested.

## System logo

The 1∶1 transparent [Novae logo](branding/logos/novae-linux.png) supplies 11 hicolor sizes from 16 to 512 pixels. The release package links `/etc/os-release` and `/etc/lsb-release` to Novae metadata. The freedesktop `LOGO` key selects the icon name `novae-linux`. The LSB file also includes the optional Novae extension `DISTRIB_LOGO`.

KDE’s **About this System** module comes from `kinfocenter`. Its system-wide `/etc/xdg/kcm-about-distrorc` points directly to the 256-pixel icon. SDDM and Calamares use the same artwork.

## Artwork

- `branding/wallpapers/novae-wallpaper.webp` — desktop wallpaper.
- `branding/grub/novae-grub-background.webp` — GRUB background, also reused by the boot splash/login identity where configured.
- `branding/previews/index.html` — offline gallery of high-resolution SVG previews for visual QA. The original SVG artwork remains editable.

The supplied wallpaper and GRUB background are retained byte-for-byte. Update canonical artwork sources and run `scripts/sync-branding.sh` to propagate package payload copies.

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
- Installed system boots and retains NovaeDark, SDDM, GRUB, Plymouth, Kitty, Fastfetch, and wallpaper defaults.
- Package upgrade testing confirms Novae-owned files remain managed by Novae packages and upstream upgrades do not silently erase branding.

## Contributing

Read [AGENTS.md](AGENTS.md) before making changes. Preserve existing source directories and package payloads. Prefer editing canonical source files and running the repository synchronization scripts over manually editing duplicated generated copies.

## License

See [LICENSE](LICENSE). Third-party software, fonts, and externally sourced artwork remain subject to their respective licenses.

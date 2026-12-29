<div align="center">

<img src="branding/logos/novae-logo.svg" alt="Novae Linux" width="180">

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
- GitHub Actions pipeline for Archiso builds and ISO/checksum artifacts.

## Repository layout

```text
.github/workflows/       GitHub Actions build
AGENTS.md                Contributor and coding-agent rules
branding/                GRUB, SDDM, Plymouth, Calamares, logos, wallpapers
fastfetch/               Fastfetch configuration and Novae logo
kitty/                   Kitty themes and theme switcher
packages/                Novae release, branding, and installer packages
profile/                 Archiso live profile and filesystem overlay
scripts/                 CI build, branding sync, GRUB patch, validation
themes/NovaeDark/         Plasma, Aurorae, Look-and-Feel, color scheme
themes/NovaeLight/        Plasma, Aurorae, Look-and-Feel, color scheme
```

## Build through GitHub Actions

No local build is required for the intended workflow.

1. Push the repository to the `main` branch.
2. Open **Actions → Build Novae Linux ISO**.
3. Select **Run workflow** for a manual build, or let a push to `main` trigger it.
4. Inspect the complete job log if any step fails.
5. Download the `novae-linux-iso` artifact from a successful run. It includes the ISO and SHA-256 checksum.

The workflow uses `archlinux:latest`, installs build dependencies, runs validation, calls `scripts/ci-build.sh`, and uploads the resulting ISO and checksum. The build script is the source of truth for root filesystem assembly and Archiso invocation.

## Offline installation design

The intended install model embeds a complete Novae target filesystem in the ISO as `novae-rootfs.squashfs`. Calamares deploys that image using its `unpackfs` module rather than running `pacstrap` on the target or downloading an operating system during installation.

The CI build script assembles the target filesystem from the installed-system package set and Novae release/branding packages, then includes the filesystem image in the ISO. Live-only installer components are kept separate from the installed target.

A network connection should not be required to install the operating system from the ISO. Network access is still needed for later package updates and online tasks. Partitioning and bootloader behavior must be tested in virtual machines using supported firmware modes before release.

## Artwork

- `branding/wallpapers/novae-wallpaper.webp` — desktop wallpaper.
- `branding/grub/novae-grub-background.webp` — GRUB background, also reused by the boot splash/login identity where configured.
- `branding/previews/index.html` — offline gallery of high-resolution SVG previews for visual QA. SVG source remains editable and is the installed artwork.

The supplied wallpaper and GRUB background are retained byte-for-byte. Update canonical artwork sources and run `scripts/sync-branding.sh` to propagate package payload copies.

## Build-time filesystem details

- The target root is assembled in a directory-based chroot. Its initramfs is generated with the `autodetect` hook skipped (`mkinitcpio -P -S autodetect`) so the image does not depend on the GitHub runner's mount topology or hardware.
- `/etc/vconsole.conf` is supplied by the Novae branding package and is present in both the live image and installed target.
- SquashFS excludes only `system.posix_acl_access` and `system.posix_acl_default` xattrs, which are the unsupported prefixes emitted by the build toolchain. Other extended attributes remain enabled.

## Validation

From the repository root:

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
- Calamares completes an installation from the embedded target filesystem without network access.
- Installed system boots and retains NovaeDark, SDDM, GRUB, Plymouth, Kitty, Fastfetch, and wallpaper defaults.
- Package upgrade testing confirms Novae-owned files remain managed by Novae packages and upstream upgrades do not silently erase branding.

## Contributing

Read [AGENTS.md](AGENTS.md) before making changes. Preserve existing source directories and package payloads. Prefer editing canonical source files and running the repository synchronization scripts over manually editing duplicated generated copies.

## License

See [LICENSE](LICENSE). Third-party software, fonts, and externally sourced artwork remain subject to their respective licenses.

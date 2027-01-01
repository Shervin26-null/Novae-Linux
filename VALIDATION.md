# Multi-desktop installer and theming revision — 31 December 2026

The KDE Plasma live ISO remains unchanged as the live desktop. Calamares now offers six required single-choice profiles. The target copy removes the live Plasma session packages before the selected desktop is downloaded with the pacman `packages` job. SDDM remains the configured display manager. GTK 3/4 themes, GNOME Shell CSS, COSMIC mode/background setup, Xfce wallpaper settings, Openbox tint2/Rofi presets, Sway config, and Qt6ct integration are staged through `novae-branding`. Welcome now chooses desktop-aware settings and software-center launchers. Welcome, Drivers, and DevTools share desktop-neutral Qt helpers that detect all six supported sessions, resolve optional desktop utilities without assuming KDE, and honor the explicit Novae dark/light color-scheme environment setting. Their package manifests and unit tests cover the six-desktop detection matrix.

| Check | Result | Scope |
|---|---|---|
| Shell syntax | **Passed** | `bash -n` through `scripts/validate.sh` and direct syntax checks for the desktop theme, target setup, and installer scripts. |
| Calamares YAML and packagechooser structure | **Passed (static)** | `scripts/check-desktops.py`, `scripts/check-overlay.py`, YAML parsing and Calamares ordering checks. No Calamares runtime was available. |
| Desktop profile package names against current Arch repositories | **Partially checked** | COSMIC session dependencies and representative GNOME, Xfce, Openbox and Sway package names were checked against the current Arch package index. A complete pacman resolution transaction remains outstanding. |
| Branding payload synchronization | **Passed** | `scripts/sync-branding.sh` ran; `scripts/check-desktops.py` verified canonical GTK, GNOME Shell, Openbox, wallpaper and script payloads. |
| Project static validation | **Passed** | `bash scripts/validate.sh` passed all existing kernel, driver, devtools, welcome, overlay, metadata, YAML, JSON, XML, SVG and desktop-profile checks. |
| Qt application compilation and offscreen tests | Not run | Qt 6 development libraries and `desktop-file-validate` are not installed in this environment. |
| Arch package builds and package ownership/upgrade tests | Not run | Requires makepkg and a disposable Arch Linux environment. |
| Online Calamares install for all six desktops | Not run | Requires the built ISO, network access and disposable virtual machines. |
| SDDM login, desktop appearance and first-login applications | Not run | Requires booting installed targets into each of the six sessions. |
| ISO size comparison, BIOS/UEFI boot and release workflow | Not run | No ISO was built or booted in this environment. |

Do not treat the desktop package choices as release-qualified until the package-resolution, online install, SDDM login and first-boot checks have passed for each profile. The exact current COSMIC package set is based on the Arch `cosmic` group and `cosmic-session` dependency metadata; the group is deliberately not installed wholesale because the installer should not prompt for an interactive group member selection.

---

# Novae Linux 0.1 validation

## Novae Drivers 1.0.0-1

This revision starts at Git commit `f50c8cc`. Tests cover the driver manager. Full distribution release gates remain open.

| Check | Result | Scope |
|---|---|---|
| Package build | Passed | C++26, GCC 14, Qt 6.8, makepkg 7.0. The isolated build skipped the host package inventory check. Guest pacman checked runtime dependencies on installation. |
| Source and CI checks | Passed | Package digests, desktop entry, SVG rasterization, repository validation, kernel tests, ShellCheck for the new build script and actionlint. |
| Detection fixtures | Passed | Intel, Radeon, supported and legacy NVIDIA, hybrid graphics, VFIO, missing headers, network firmware, USB lighting, keyboard and display backlights. |
| Package resolution | Passed | Pacman resolved 29 allowlisted package names individually in print-only mode. |
| Package installation and ownership | Passed | QEMU guest with Qt 6.12, an unprivileged offscreen launch, a same-version reinstall, verification of all package paths and removal. |
| Emulated Ethernet | Passed | The scanner reported an unbound Intel 8086:100e. After the test harness loaded e1000, the scanner reported the active driver in Not needed. |
| Confirmation and installation | Passed | A Qt harness exercised the actual review dialog in an administrative test session with polkit and a local repository. Declining left brightnessctl absent. Approving installed it. Removing Drivers left the requested tool installed. |
| Physical hardware and KDE password dialog | Not run | Real GPU switching, firmware loading, Secure Boot, physical RGB control and the interactive authentication agent still need hardware testing. |
| Version upgrade and distribution-wide package ownership | Not run | Reinstallation covered Drivers only. |
| GitHub Actions workflow completion, full package set, ISO generation and checksum | Not run | Source-level integration checks only. |
| BIOS and UEFI ISO boot, offline Calamares installation and installed first boot | Not run | The QEMU tests used a disposable package test system. |


## Novae Welcome integration — 31 December 2026

| Check | Result | Scope |
| --- | --- | --- |
| Repository validation | **Passed** | `bash scripts/validate.sh`; shell syntax, package source digests, SVG/XML, YAML/JSON, existing kernel tests, installer invariants and Novae Welcome integration checks. |
| Welcome package metadata | **Passed** | PKGBUILD and `.SRCINFO` source lists, SHA-256 digests, runtime dependencies, desktop entries, first-run autostart, and ISO package inclusion. |
| Update-check safety | **Passed** | Static inspection confirms the welcome app uses `pacman -Qu` only and does not invoke package installation or system upgrades. |
| Qt compilation and GUI tests | **Not run** | This environment does not contain Qt 6 development packages or `desktop-file-validate`. The Arch Linux Actions package job runs the actual build, tests and offscreen smoke test. |
| Arch package installation and file ownership | **Not run** | Requires `makepkg` and a disposable Arch Linux package environment. |
| GitHub Actions completion and ISO build | **Not run** | Workflow changes passed YAML parsing; no Actions run was started. |
| BIOS/UEFI boot, Calamares installation and installed first login | **Not run** | Requires a built ISO and disposable virtual machines. |


## Novae DevTools 1.0.0-1

The project started at commit `b06b3de`. The GitHub archive and uploaded copy had the same SHA-256 digest. The following results cover the DevTools changes. The earlier sections below describe prior revisions.

| Check | Result | Scope |
| --- | --- | --- |
| Source and workflows | Passed | `scripts/validate.sh` including package metadata and eight kernel tests, ShellCheck on the new build script, actionlint on both workflows, XML parsing and librsvg rasterization of 72 SVGs. |
| C++26 and Qt Widgets | Passed | GCC 14 with Qt 6.8 and GCC 16.2 with Qt 6.12.1. The native GUI links Qt Core, Gui, Widgets and SVG. The helper has no Qt dependency. |
| Package build | Passed | Clean build and checks with makepkg 7.0. For the delivered package, GCC 16.2 used a matching Arch sysroot. Arch makepkg 7.1.0 in QEMU checked the source digests and dependencies, reused the compiled objects, linked the GUI, ran tests and produced the x86-64 package as an unprivileged user. |
| Catalog | Passed | 155 distinct names in core and extra. Pacman resolved each entry and all eight kits in print-only mode. Only the two sample packages below were installed through the helper. |
| Store behavior | Passed | Offscreen Qt tests covered search, categories, installed versions, deduplication, selection, cancel, refresh, resizes, prompt parsing and rejection of invalid arguments. The screenshots in `docs/` show the actual Qt widgets with a pacman inventory. |
| Installation, upgrade and ownership | Passed | QEMU ran a disposable Arch userspace with pacman 7.1 and Qt 6.12.1. Upgraded a temporary 0.9.9 packaging fixture to 1.0.0-1, reinstalled it and checked all five owned paths, executable modes and preservation of an unrelated user file. The installed app opened offscreen as a non-root user. |
| Installer transactions | Passed | The Qt review dialog ran pkexec and the packaged helper as an administrator in the test guest. Declining installed nothing. Approving installed Ninja 1.13.2 and nlohmann-json 3.12.0 from a file repository. Ninja ran and the header was present. Removing DevTools removed its helper and left both tools installed. Unprivileged direct execution and invalid arguments were rejected. |
| KDE authentication dialog | Not run | The VM used an administrator for the transaction and had no interactive Plasma session. |
| Other Novae packages and kernel build | Not run | No change to the kernel recipe or kernel caches. |
| GitHub Actions workflow completion, ISO generation and ISO checksum | Not run | Both workflow files passed static validation. |
| Novae BIOS and UEFI boot, offline Calamares installation and installed-system first boot | Not run | The package test VM used a separate kernel and filesystem. |
| Full distribution upgrade | Not run | The upgrade test covered DevTools only. |

During the Arch packaging run `libfakeroot` reported `payload not recognized!`. The build finished successfully. A separate inspection verified the recipe digest against `.BUILDINFO`, all seven file hashes in `.MTREE`, every owner and every file mode. Pacman reported zero altered files after upgrade and reinstall. The package also passed a `repo-add` test.

The unsigned test package has SHA-256 `39b5de4a09a9cb9ac35afa29ca3507c2a85befd90839abadd96df63590459c2f`. Future Actions builds generate their own checksums.

## Compiler cache revision

| Check | Result | Scope |
| --- | --- | --- |
| Source validation | Passed | Eight kernel tests, project validator, syntax and workflow checks. A nested Makefile verified the command-line origins of both compiler variables. |
| Compiler routing | Passed | An instrumented pass-through wrapper and real Make and GCC compiled two small C files. The original recipe bypassed the wrapper. The revised recipe invoked it twice. The objects were byte-identical across recipes. Changed input and compiler errors were also tested. |
| Native ccache | Not run locally | The validation environment lacked ccache. The Actions job runs an isolated hit and invalidation test before building Linux and checks the actual kernel build counters separately. |
| Release tests | Not run | Arch package builds, the GitHub Actions workflow, ISO generation and checksum, BIOS and UEFI boots, offline installation, first boot and upgrades remain unverified for this revision. |

## GRUB revision from `backup(4).tar`

| Check | Result | Scope |
| --- | --- | --- |
| Source validation | Passed | `bash scripts/validate.sh` including six existing kernel tests, the theme payload, control dimensions, installer defaults and repeatable GRUB patching |
| Profile staging | Passed | The real staging script processed a representative releng fixture. Kernel paths, accessibility shortcuts, serial output and the generated PNG controls were checked. Four template variants passed, and two malformed fixtures were rejected without changes. |
| Layout | Passed | Geometry checks covered 12 screen sizes from 640×480 to 3840×2160. The previews use the supplied background, packaged controls and DejaVu Sans with representative menu entries. |
| Native GRUB and VM tests | Not run | GRUB font generation, `grub-script-check`, ISO assembly and booting the result require the build environment. The previews are software renders. |

## Earlier kernel revision

The earlier revision started from `backup(2).tar` and added the custom Novae kernel. Its previous ISO size and build results do not establish the size or bootability of this revision.

## Source and simulation results

| Check | Result | Scope |
| --- | --- | --- |
| `bash scripts/validate.sh` | Passed | Shell syntax, live and disk presets, hook filtering, KDE metadata, JSON, JSONC, XML, YAML, workflow shell blocks, Calamares configuration, installer ordering and source paths |
| Artwork and release preservation | Passed | Rendered all 71 SVGs through librsvg. The supplied wallpaper, GRUB background, square logo and workflow from the ZIP utility step through release publication match the input bytes. |
| Kernel tests | Passed | Six tests exercise configuration merging with a synthetic seed, rejected options, package metadata and local digests, firmware dependencies, boot menus, checksum handling, header mismatches and integration paths |
| QEMU test program | Passed | The C compiler checked syntax and warnings. The program was not booted. |
| Profile staging | Passed | A releng fixture and the real staging scripts exercised image conversion, GRUB, Syslinux, the new preset and exclusion of releng login files. A metadata test double exercised the non-root validation branch. |
| Installer kernel selection | Passed | A temporary directory exercised the restoration block from `prepare-target`. It restored one `linux-novae` image and rejected stock and duplicate kernels. |
| Package file staging | Passed | Tested both split package functions against simulated Kbuild outputs and ran the firmware manifest function. No kernel compilation or package transaction was performed. |
| ISO verifier regression | Passed | Fixture command outputs passed the consistent-image case. Wrong kernel, wrong config, stock package identity, missing EFI loader, baked-in login, incorrect Calamares preset and an autodetect log entry were rejected. |

## Full distribution release gates

| Gate | Result |
| --- | --- |
| Full ISO package resolution, kernel `makepkg` build, kernel.org download and Kconfig resolution | Not run |
| Kernel signatures, external module compilation and QEMU kernel boot in Actions | Not run |
| GitHub Actions ISO build, release creation, ISO size and ISO checksum | Not run |
| BIOS and UEFI ISO boot, KDE login and live initramfs inspection | Not run |
| Offline Calamares installation, encryption and first boot from disk | Not run |
| Intel and AMD hardware acceleration and device passthrough | Not run |
| Distribution-wide pacman upgrade and package ownership tests | Not run |

## Release procedure

Run the workflow on GitHub. Inspect the resolved config, the module test and the serial console result in the kernel job. The ISO job should report a single system filesystem, show the kernel release and verify the ISO hash. Record the measured size for this revision.

Boot disposable BIOS and UEFI VMs. Disconnect networking and leave installation media attached until Calamares finishes. Verify that `novae` authenticates the installer and choose a different account and password for the installation. Include an encrypted installation test. Reboot without the ISO. Check that live autologin, the temporary account, installer actions, Archiso hooks and the live boot preset are gone.

Follow the [running kernel checks](kernel/README.md#verify-a-running-installation). Confirm that GRUB selects `vmlinuz-linux-novae`, SDDM opens, Plasma uses NovaeDark, and KDE About, nterm and Fastfetch display Novae branding. Repeat the checks after upgrading a snapshot, including the following ownership checks.

```bash
cat /etc/os-release /etc/lsb-release
pacman -Qo /etc/novae-release /etc/novae-lsb-release /usr/share/icons/hicolor/256x256/apps/novae-linux.png
pacman -Qo "/usr/lib/modules/$(uname -r)/vmlinuz" "/usr/lib/modules/$(uname -r)/build/.config"
pacman -Qo /usr/share/linux-novae/firmware-packages
systemctl is-enabled sddm NetworkManager
```


Application compile status for the desktop-independent integration update: **not run** in this container because Qt 6 development headers and pkg-config modules (`Qt6Widgets`, `Qt6Svg`, and `Qt6Concurrent`) are not installed. `make check` was attempted for all three applications and stopped at missing Qt headers before compilation. Run the package checks in the Arch Linux CI build environment to complete compile and offscreen UI tests.

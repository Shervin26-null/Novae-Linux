# AGENTS.md — Novae Linux contributor and coding-agent contract

These instructions apply to the entire repository.

## Mission and invariants
- Build a real bootable and installable Novae Linux distribution; screenshots and mockups are not deliverables.
- User-facing identity: `NAME="Novae Linux"`, `ID=novae`, `VERSION_ID="0.1"`, rolling release model.
- KDE Plasma is the live ISO desktop. Calamares offers KDE Plasma, GNOME, COSMIC, Xfce, Openbox, and Sway as downloadable target desktop profiles. NovaeDark is the default across sessions; NovaeLight remains available.
- Use Archiso and build through GitHub Actions in `archlinux:latest`.
- Preserve the supplied wallpaper and GRUB background byte-for-byte.
- Calamares must unpack the base OS from the single read-only Archiso filesystem. The selected desktop is downloaded through the target pacman package job; require network access for that step. Keep the live session’s writable layer out of the installation source.
- Never claim build, boot, installation, or upgrade tests passed unless actually executed.

## Preserve the repository
1. Inspect files and references before editing.
2. Preserve existing directories, package recipes, scripts, metadata, themes, and artwork.
3. Never recreate the project from a smaller hand-written file list.
4. Avoid deleting files to make validation pass.
5. Treat `packages/*/payload/` as package-owned install payloads. Update canonical source files and use `scripts/sync-branding.sh` to propagate changes.

## SVG and visual asset rules
- Every SVG must be valid XML with the SVG namespace `http://www.w3.org/2000/svg`.
- Provide an explicit `viewBox`; provide intrinsic width/height for standalone logos and icons.
- Use explicit fill/stroke colors. No remote fonts, scripts, external images, or network dependencies.
- For Plasma SVG theme assets, preserve expected element IDs and theme structure; generic XML validity alone does not prove Plasma compatibility.
- Test SVGs by XML parsing and rasterization (CairoSVG, librsvg/rsvg-convert, or Inkscape).
- Inspect window-control icons at small sizes.
- Keep package payload copies synchronized with canonical source artwork.

## Desktop integration rules
- Keep the live ISO on KDE Plasma only; do not add GNOME, COSMIC, Xfce, Openbox, or Sway packages to `profile/packages.x86_64`.
- Install the selected target desktop through Calamares `packagechooser` and the pacman `packages` job, not through a second embedded filesystem.
- Preserve SDDM as the display manager for every session. Do not enable GDM or greetd.
- Keep the Novae theme helper and Qt applications independent of KDE libraries. Provide GTK, Qt, GNOME, COSMIC, Xfce, Openbox, Sway, and Plasma-specific integration as optional adapters.
- Keep desktop selection, theme payloads, and package recipes synchronized with validation tests.

## KDE theme rules
- Keep color schemes, Plasma desktop themes, Aurorae decorations, and Look-and-Feel packages distinct and correctly installed.
- NovaeDark must be the live and new-user default; NovaeLight must remain selectable.
- Maintain readable foreground/background contrast.
- Preserve Plasma SVG theme element IDs.

## Packaging and upgrade safety
- Use `novae-release`, `novae-branding`, and `novae-calamares` for Novae-owned files.
- Keep PKGBUILD and `.SRCINFO` synchronized.
- Prefer upstream-supported drop-in configuration directories.
- Do not claim pacman cannot overwrite files. Test package upgrades and configuration preservation.

## Kernel rules

- Maintain `kernel/linux-novae/PKGBUILD` and `kernel/linux-novae-firmware/PKGBUILD`. Build the runtime and headers from the same Kbuild output. Update the source digest and both local file digests as needed.
- Keep the signed package configuration as the hardware baseline. Never derive it from the Actions host. Keep both Intel and AMD KVM modules available.
- Use `linux-novae` in both mkinitcpio presets, both boot menus and Calamares. Keep all three kernel packages in the shared filesystem and out of `live-packages`.
- Run the source tests and retain the CI checks of packaged modules, an external module build, and a QEMU boot. A kernel probe reaching PID 1 does not establish that the full ISO or installer works.

## Installer and boot rules
- Stage the profile and overlay once. Let mkarchiso compress one shared system. Never embed a second OS image.
- Calamares `unpackfs` must read `/run/archiso/bootmnt/novae/x86_64/airootfs.sfs`.
- Create the shared live credentials at boot only. Remove live services, installer privileges and packages from the target. Restore the packaged kernel and disk preset before rebuilding the initramfs.
- The installed target must receive Novae release/branding packages and boot configuration before first boot.
- Do not add destructive custom partition scripts or silently erase user data.
- Keep GRUB menu text away from the logo in the supplied background.
- Plymouth must match the supplied GRUB artwork without adding a loading bar.
- Test BIOS/UEFI boot, partitioning, encryption, initramfs, GRUB, and first boot in a VM.

## CI and shell rules
- GitHub Actions must build in `archlinux:latest` using Archiso.
- Trigger on pushes to `main` and `workflow_dispatch`.
- Fail on errors and keep logs useful.
- Generate SHA-256 checksums and publish the existing ZIP volumes to the tagged GitHub release.
- Do not depend on files generated manually on a developer's computer.

## Required quality gates
Run `bash scripts/validate.sh`. Also verify package builds, workflow completion, ISO checksum, UEFI/BIOS VM boot, offline Calamares installation, installed-system first boot, and upgrade/ownership behavior. Report each as **passed**, **failed**, or **not run**. Never label the project production-ready while a release gate remains untested.

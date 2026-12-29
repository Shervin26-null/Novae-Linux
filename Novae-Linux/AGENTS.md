# AGENTS.md — Novae Linux contributor and coding-agent contract

These instructions apply to the entire repository.

## Mission and invariants
- Build a real bootable and installable Novae Linux distribution; screenshots and mockups are not deliverables.
- User-facing identity: `NAME="Novae Linux"`, `ID=novae`, `VERSION_ID="0.1"`, rolling release model.
- KDE Plasma is the supported desktop. NovaeDark is the default; NovaeLight remains available.
- Use Archiso and build through GitHub Actions in `archlinux:latest`.
- Preserve the supplied wallpaper and GRUB background byte-for-byte.
- Calamares must deploy the CI-built embedded target filesystem. Never replace this with `pacstrap` or online bootstrap on the target machine.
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

## Installer and boot rules
- Build the target root filesystem during CI and embed it in the ISO.
- Calamares `unpackfs` must point to the exact image path in the ISO.
- The installed target must receive Novae release/branding packages and boot configuration before first boot.
- Do not add destructive custom partition scripts or silently erase user data.
- Keep GRUB menu text away from the logo in the supplied background.
- Plymouth must match the supplied GRUB artwork without adding a loading bar.
- Test BIOS/UEFI boot, partitioning, encryption, initramfs, GRUB, and first boot in a VM.

## CI and shell rules
- GitHub Actions must build in `archlinux:latest` using Archiso.
- Trigger on pushes to `main` and `workflow_dispatch`.
- Fail on errors and keep logs useful.
- Generate SHA-256 checksums and upload ISO artifacts.
- Do not depend on files generated manually on a developer's computer.

## Required quality gates
Run `bash scripts/validate.sh`. Also verify package builds, workflow completion, ISO checksum, UEFI/BIOS VM boot, offline Calamares installation, installed-system first boot, and upgrade/ownership behavior. Report each as **passed**, **failed**, or **not run**. Never label the project production-ready while a release gate remains untested.


## Build-container filesystem validation
- Never recursively lint generated `work/` or `out/` package trees as if they were Novae source. Upstream packages may ship JSONC examples with comments.
- Validate only Novae-owned Fastfetch configuration copies and keep the three copies byte-identical.
- The installed target root must receive `/etc/vconsole.conf` through the Novae branding package; the live overlay uses the same canonical source.
- Target initramfs generation happens in a directory chroot. Skip `autodetect` for that build so runner mount topology is not mistaken for the installed machine's root filesystem.
- Keep SquashFS extended attributes enabled, excluding only the unsupported `system.posix_acl_access` and `system.posix_acl_default` ACL xattrs. Do not blanket-disable all xattrs without a documented security/compatibility review.

# Validation report

## Source preservation
- Original archive: `Novae-Linux-ready(1).zip`.
- Original file entries preserved: 187 / 187.
- Additional files: 37 (README, AGENTS, validation/manifest and SVG visual QA gallery).
- Original source directories, themes, package recipes, scripts, and payloads retained.
- Supplied wallpaper and GRUB background match uploads byte-for-byte.

## Checks passed
- Original ZIP CRC/integrity check.
- Repository's own `bash scripts/validate.sh` (exit code 0).
- SVG XML namespace and `viewBox` validation: 71 files.
- SVG rasterization with CairoSVG: 71 files.
- SVG preview gallery: 33 high-resolution previews for unique SVG artwork.
- Shell syntax (`bash -n`): 6 scripts.
- Workflow YAML parsing: 1 files.
- Calamares YAML configuration parsing: 10 files (YAML-formatted configs parsed where applicable).
- WebP decoding: 5 images.
- Required executable permissions checked.
- Original wallpaper and GRUB artwork preserved byte-for-byte.
- Final ZIP integrity and original-file path comparison.

## Not run
- GitHub Actions execution and Archiso ISO build.
- Package dependency resolution and `makepkg` builds.
- Calamares runtime validation against the exact built package version.
- BIOS/UEFI VM boot and live desktop test.
- End-to-end offline installation and installed-system first boot.
- Pacman upgrade/ownership regression test.

## Inventory
- Files: 224
- Uncompressed file bytes: 1,870,964

The archive is a validated source project, not proof of a successful ISO build or installation.

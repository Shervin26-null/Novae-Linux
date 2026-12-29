# Validation report — current project repair

## Repairs applied

1. **Fastfetch JSONC false positive:** `scripts/validate.sh` no longer recursively scans generated `work/` and `out/` package trees. It validates the three Novae-owned Fastfetch config copies explicitly. This prevents upstream Fastfetch example files (such as `examples/8.jsonc`, which may contain legal JSONC comments/trailing commas) from being parsed as strict Novae JSON.
2. **mkinitcpio root detection:** the target initramfs build now uses `mkinitcpio -P -S autodetect`. The target root is a directory-based chroot, not a booted/mounted target root; skipping the hardware/root autodetection hook avoids probing the GitHub runner's mount topology. Generic initramfs images are larger but portable.
3. **Missing vconsole configuration:** added canonical `branding/system/vconsole.conf` and installed it through `novae-branding` to `/etc/vconsole.conf`. The live overlay, package payload and source are identical. The package marks it as a backup config to preserve local edits.
4. **SquashFS ACL xattr warning:** the mksquashfs command now excludes only `system.posix_acl_access` and `system.posix_acl_default` with `-xattrs-exclude`; other extended attributes remain enabled.

## Checks passed

- Original uploaded archive CRC test.
- All original file paths preserved: 224 / 224.
- Repository validator: `bash scripts/validate.sh` exit code 0.
- Branding synchronization: `bash scripts/sync-branding.sh` exit code 0.
- Generated upstream Fastfetch JSONC exclusion regression test: passed (an upstream-style JSONC example was placed under `work/target-root/.../examples/8.jsonc`; validation still passed).
- SVG XML namespace and `viewBox` validation plus CairoSVG rendering: 71 files.
- Shell syntax (`bash -n`): 6 scripts.
- GitHub Actions YAML parsing: 1 file(s).
- Calamares YAML configuration parsing: 10 files inspected.
- WebP decoding: 5 images.
- Three Novae Fastfetch JSONC files parse and are byte-identical.
- Live/source/package `/etc/vconsole.conf` files are identical.
- Original supplied wallpaper and GRUB artwork remain byte-for-byte identical to the uploads.
- ZIP archive CRC and original-path preservation will be rechecked after packaging.

## Not run

- GitHub Actions workflow execution.
- Archiso build and produced ISO checksum.
- `makepkg` package builds and current Arch dependency resolution.
- Runtime mkinitcpio execution inside `arch-chroot` (mkinitcpio is not installed in this validation runtime).
- Runtime mksquashfs execution and inspection (mksquashfs is not installed in this validation runtime).
- Calamares runtime validation against the exact built package version.
- BIOS/UEFI VM boot and live desktop test.
- End-to-end offline installation and installed-system first boot.
- Pacman upgrade/ownership regression test.

## Inventory

- Files: 226
- Uncompressed file bytes: 1,880,691

**Status:** source-level fixes and checks passed. This does not claim the ISO has been built or boot-tested.

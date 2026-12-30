# Novae Linux 0.1 validation

The input was the December 30 project archive, `backup.tar`. These results cover the source update. There is no measured ISO size or boot result for this revision yet.

## Checks completed

| Check | Result | Scope |
|---|---|---|
| Source validation | Passed | Bash syntax, Python, workflow YAML and embedded shell, Calamares settings and module order, KDE metadata, JSON, JSONC and SVG checks |
| Artwork | Passed | 71 SVG files parsed and rendered with librsvg. The supplied GRUB and wallpaper WebP files match the backup byte for byte. The square 1254-pixel PNG and all 11 hicolor exports were checked. The 256-pixel icon was inspected on light and dark surfaces. |
| Source preservation | Passed | Existing source files retained. The seven account defaults absent from the archive match the original manifest hashes. The release workflow is unchanged. |
| Package file staging | Passed | Ran all three PKGBUILD package functions in temporary directories, checked generated assets, executable modes, the sudoers mode and identity links. This exercises file installation without building Arch packages. |
| Profile staging | Passed | A releng fixture exercised GRUB patching twice, the exact boot artwork copies, profile assembly, and exclusion of releng root autologin. A test double exercised the non-root metadata branch. |
| Account and target simulation | Passed | Temporary files and simulated system commands tested creation of the temporary account, refusal outside a target, restoration of the packaged kernel, cleanup, and a bad initramfs. Tested the ext4, XFS, Btrfs and F2FS code paths without formatting disks. |
| Hook filtering | Passed | Systemd, udev, string and array inputs. The filter removes autodetect and preserves encryption, LVM, resume, keyboard and filesystem hooks. |
| ISO verifier regression | Passed | Simulated tool output accepted a single correct image. It rejected a wrong path, extra and nested images, a baked-in login, and autodetect in the build log or image configuration. |
| Upgrade simulation | Passed | Replacing upstream metadata in a temporary directory restored the Novae links. A customized LSB file survived. |
| Unit checks | Partial | Checked the live service dependency and offline enablement. Full systemd-analyze verification could not start in the workspace because its runtime directories were unavailable. |

## Release gates

| Gate | Result |
|---|---|
| Arch repository resolution, makepkg and pacman transactions | Not run |
| GitHub Actions build and release publication | Not run |
| ISO checksum and actual compressed size | Not run |
| Real live and installed initramfs inspection | Not run |
| BIOS and UEFI VM boot, KDE login and About this System | Not run |
| Offline Calamares installation, encryption and first boot | Not run |
| Real package upgrade and ownership tests | Not run |

## What to check in Actions and a VM

The build script verifies the finished ISO directory records, the staged SquashFS contents and the live initramfs. It prints sizes and verifies the ISO checksum. The existing release workflow handles ZIP volumes and their checksums separately.

Boot the result in disposable BIOS and UEFI virtual machines. Disconnect networking and leave the ISO attached until Calamares finishes. Verify that the installer authenticates as `novae` with password `novae`. Choose a different account for the installed system. Reboot without the ISO. Verify that the live account, autologin, installer action and live boot hooks are gone. Check the Novae logo under System Settings, then test a package upgrade on a snapshot.

For the installed account, check the following before and after the upgrade.

```bash
cat /etc/os-release /etc/lsb-release
pacman -Qo /etc/novae-release /etc/novae-lsb-release /usr/share/icons/hicolor/256x256/apps/novae-linux.png
lsinitcpio -c /boot/initramfs-linux.img
systemctl is-enabled sddm NetworkManager
```

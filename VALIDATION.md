# Novae Linux 0.1 validation

This revision starts from `backup(2).tar` and adds the custom Novae kernel. Its previous ISO size and build results do not establish the size or bootability of this revision.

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

## Release gates

| Gate | Result |
| --- | --- |
| Arch package resolution, real `makepkg` build, kernel.org download and Kconfig resolution | Not run |
| Kernel signatures, external module compilation and QEMU kernel boot in Actions | Not run |
| GitHub Actions ISO build, release creation, ISO size and ISO checksum | Not run |
| BIOS and UEFI ISO boot, KDE login and live initramfs inspection | Not run |
| Offline Calamares installation, encryption and first boot from disk | Not run |
| Intel and AMD hardware acceleration and device passthrough | Not run |
| Actual pacman upgrade and package ownership tests | Not run |

## Release procedure

Run the workflow on GitHub. Inspect the resolved config, the module test and the serial console result in the kernel job. The ISO job should report a single system filesystem, show the kernel release and verify the ISO hash. Record the measured size for this revision.

Boot disposable BIOS and UEFI VMs. Disconnect networking and leave installation media attached until Calamares finishes. Verify that `novae` authenticates the installer and choose a different account and password for the installation. Include an encrypted installation test. Reboot without the ISO. Check that live autologin, the temporary account, installer actions, Archiso hooks and the live boot preset are gone.

Follow the [running kernel checks](kernel/README.md#verify-a-running-installation). Confirm that GRUB selects `vmlinuz-linux-novae`, SDDM opens, Plasma uses NovaeDark, and KDE About, Kitty and Fastfetch display Novae branding. Repeat the checks after upgrading a snapshot, including the following ownership checks.

```bash
cat /etc/os-release /etc/lsb-release
pacman -Qo /etc/novae-release /etc/novae-lsb-release /usr/share/icons/hicolor/256x256/apps/novae-linux.png
pacman -Qo "/usr/lib/modules/$(uname -r)/vmlinuz" "/usr/lib/modules/$(uname -r)/build/.config"
pacman -Qo /usr/share/linux-novae/firmware-packages
systemctl is-enabled sddm NetworkManager
```

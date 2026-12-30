# Novae kernel

The first job in [Build Novae Linux ISO](../.github/workflows/build-iso.yml) compiles an x86-64 kernel from the [Linux 7.3.11 source archive](https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.11.tar.xz). The [recipe](linux-novae/PKGBUILD) pins the archive’s [published SHA-256 digest](https://cdn.kernel.org/pub/linux/kernel/v7.x/sha256sums.asc). The expected release string is `7.3.11-novae-1`.

| Package | Contents |
| --- | --- |
| `linux-novae` | Kernel image, in-tree driver modules, package identity, effective configuration and build input versions |
| `linux-novae-headers` | Matching Kbuild tree, generated headers, configuration, build tools and `Module.symvers` for external modules |
| `linux-novae-firmware` | Firmware dependency manifest and required vendor packages, including both CPU microcode families, Marvell, QLogic, SOF and ALSA firmware |

The first two packages come from one compilation. The headers require the exact matching kernel version. The [firmware package](linux-novae-firmware/PKGBUILD) uses pacman dependencies so vendors’ packages retain ownership of the firmware files and can update them. Kernel compilation happens only in Actions. The installer uses the resulting packages offline.

## Compiler cache in Actions

The kernel job restores up to 3 GB of ccache data from `~/.cache/ccache/` into `/ccache` in the build container. The Actions cache also preserves the kernel build directory, including its generated build files and any signing material it contains. Cache ownership returns to the runner when the container exits.

The kernel recipe passes `CC="/usr/lib/ccache/bin/gcc"` and `HOSTCC="/usr/lib/ccache/bin/gcc"` to Make on the command line so recursive builds use the wrapper. ccache checks the compiler contents. The runtime and installed headers do not require ccache.

Before compiling Linux, [the cache test](tests/check-ccache.sh) builds two small C files twice in a temporary cache. It expects two hits on the second pass and recompiles after changing one file. These checks do not contribute to the real kernel statistics. The log section **Kernel compilation statistics for this run** shows the kernel cache hits and misses. A cold build may have zero hits. The job reports an error if no cacheable compiler calls reach the mounted cache.

## Driver selection

The build reads `.config` from the signed `linux-headers` package inside the build container. The script [config.py](linux-novae/config.py) merges [novae.config](linux-novae/novae.config) over this full distribution configuration, retains existing built-in drivers and disables tuning for the runner’s CPU. Kbuild resolves the settings using `olddefconfig`. The signed package and compiler versions can change between runs. The job records the seed hash and the final configuration.

- Standard x86-64 KVM host support includes the common KVM core plus both Intel VT-x and AMD-V backends as signed modules, with IOMMUs, VFIO PCI, vhost, bridges, TUN and VirtIO. Protected KVM is explicitly forbidden by the config audit; it is not the standard x86 KVM host interface. Guest drivers are also requested for Hyper-V, VirtualBox and VMware.
- Storage includes NVMe, AHCI, USB, device mapper, LUKS support, common RAID levels, ext4, Btrfs, XFS, F2FS, EROFS, bcachefs where provided by the pinned kernel, JFS, NILFS2, ReiserFS, GFS2, OCFS2, UFS, HFS/HFS+, EFS, MINIX, ROMFS, SYSV and other legacy filesystems. Interoperability includes NTFS3, exFAT, VFAT, ISO9660, UDF, NFS, CIFS/SMB, 9p, Ceph, AFS and FUSE/virtiofs. Encryption, verity, quotas, fanotify, cachefiles and overlay features are requested where supported by upstream Kconfig. The installer still controls which layouts it offers.
- The desktop configuration requests Intel i915 and Xe, AMDGPU, Radeon, Nouveau, Wi-Fi, Ethernet, Bluetooth, audio, HID, webcams and power management from the base configuration.
- Containers have namespaces, cgroups, OverlayFS, virtual Ethernet and nftables. The live medium uses SquashFS with Zstandard compression.
- The hosted build omits DWARF and BTF to reduce intermediate disk use. Tools that rely on the kernel’s BTF metadata may need a different build. This kernel does not ship proprietary GPU drivers or provide a Secure Boot signing chain.

The configuration checker fails if a required option is lost during dependency resolution. Secondary requests that the pinned kernel cannot satisfy are reported in the job log. Hardware support also depends on device firmware and drivers.

## Extended kernel capabilities

The configuration additionally requests common Linux execution formats
(`binfmt_misc`), mount and namespace primitives used by chroot/container tools,
and a broad cgroup v1/v2 controller set (CPU, cpuset, memory, pids, devices,
freezer, I/O, hugetlb, RDMA, BPF and pressure-stall information). It enables
AppArmor, SELinux, Landlock, Yama, TOMOYO, Smack, audit, IMA/EVM and supporting
security interfaces where the pinned Kconfig exposes them. AppArmor and SELinux
kernel support does not install policy packages, load policy, or automatically
activate/enforce both frameworks; userspace policy and boot configuration are
required. The selected default LSM order is recorded in `CONFIG_LSM`.

Container networking requests include bridge, veth, VLAN, VXLAN, Geneve,
macvlan/ipvlan, conntrack, nftables and compatibility iptables hooks, plus
WireGuard and common tunnel interfaces. This supplies kernel primitives used
by Docker, Podman and Kubernetes; it does not install or configure those
runtimes, firewall rules, storage drivers, cni plugins or orchestration agents.
Likewise, `chroot` is provided by userspace coreutils; the kernel supplies the
syscalls and namespaces. `binfmt_misc` handlers (for example QEMU user-mode
emulation) must be registered by userspace.

More device classes are requested for removable media, USB serial adapters,
CAN, PPP, MTD, thermal/monitoring, watchdog, media, NFC, RF-kill, gadget mode
and additional SATA/MMC controllers. Optional requests can be unavailable or
renamed in the pinned upstream Kconfig; the configuration checker reports
these without silently claiming runtime availability. The effective resolved
`.config` from the actual kernel build remains authoritative.

## Build and installation checks

1. The dedicated Actions job installs build dependencies inside `archlinux:latest`. An unprivileged user runs `makepkg`. The package tests unpack the binaries, check KVM module signatures and release strings, and compile a small external C module against the packaged headers.
2. QEMU boots the packaged kernel with software CPU emulation and a minimal test initramfs. The test passes only when PID 1 prints the expected kernel release on the serial console. This probe uses no virtual disks and does not test the ISO bootloaders, KVM acceleration or Calamares.
3. The artifact `linux-novae-<run ID>` contains three `.pkg.tar.zst` files, `kernel.config`, `kernel.release`, `build-inputs` and `SHA256SUMS`. The ISO job checks the manifest and package versions before adding the packages to its temporary pacman repository.
4. Archiso boots `vmlinuz-linux-novae` with `initramfs-linux-novae.img`. Calamares takes the kernel from the read-only installation image and restores the disk preset. The two presets skip `autodetect`. The target retains the storage hooks selected by the installer and drops the live hooks.
5. The final target check compares the installed kernel and its headers, verifies both CPU backends and checks the firmware dependencies. The release ZIP workflow continues to package only the ISO.

## Verify a running installation

Run these checks after booting from the installed disk.

```bash
uname -r
pacman -Q linux-novae linux-novae-headers linux-novae-firmware
cat /usr/share/linux-novae/build-inputs
grep -E '^CONFIG_(KVM|KVM_INTEL|KVM_AMD|VFIO_PCI)=' /usr/share/linux-novae/config
modinfo -F vermagic kvm_intel
modinfo -F vermagic kvm_amd
lsinitcpio -c /boot/initramfs-linux-novae.img
ls -l /dev/kvm
```

Only the CPU-appropriate backend normally loads. To use KVM, enable Intel VT-x or AMD-V in the computer’s firmware. A virtual machine needs nested virtualization exposed by its host. Check that the signed-in user can access `/dev/kvm` before testing an accelerated guest. Device passthrough additionally requires suitable hardware, firmware settings and IOMMU groups.

## Maintaining the packages

Firmware follows normal pacman updates. The temporary ISO repository is removed during assembly. Until a Novae package repository exists, the custom kernel and its headers receive updates through new Actions builds. Review stable kernel updates regularly.

To publish a new version, update `pkgver` and the kernel.org checksum, then reset `pkgrel` to 1. For a changed configuration on the same release, increment `pkgrel`. Refresh the local source checksums and `.SRCINFO` after recipe changes. The workflow rechecks compatibility before ISO assembly.

For an existing installation, download the kernel artifact from a trusted run of this repository, extract it to an empty directory, and inspect its contents. Check the manifest there and install the packages together. Checksums detect damaged transfers. They do not authenticate the publisher.

```bash
sha256sum --strict -c SHA256SUMS &&
sudo pacman -U ./linux-novae-*.pkg.tar.zst
```

Check the mkinitcpio transaction output before rebooting. The kernel image and initramfs names stay stable across releases. Retain recovery media and test updates on a disposable VM first.

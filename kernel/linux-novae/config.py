#!/usr/bin/env python3
"""Merge Novae settings with the signed Arch seed, then audit Kconfig's result."""
from pathlib import Path
import argparse
import re
import sys

# Mount namespaces are implemented by the CONFIG_NAMESPACES infrastructure
# in this kernel tree; there is no independently selectable CONFIG_MOUNT_NS.
# These are build requirements. Other driver requests are reported if the
# selected kernel/toolchain no longer exposes them, e.g. after a rename.
REQUIRED = """
X86_64 SMP CPU_SUP_INTEL CPU_SUP_AMD IKCONFIG IKCONFIG_PROC MODULES MODULE_SIG
MODULE_SIG_ALL SERIAL_8250_CONSOLE MODULE_COMPRESS_ZSTD EFI EFI_STUB MICROCODE FW_LOADER
FW_LOADER_COMPRESS_XZ FW_LOADER_COMPRESS_ZSTD BLK_DEV_INITRD RD_XZ RD_ZSTD
BLK_DEV_LOOP BLK_DEV_NBD ISO9660_FS SQUASHFS SQUASHFS_ZSTD OVERLAY_FS
VIRTUALIZATION KVM KVM_INTEL KVM_AMD INTEL_IOMMU AMD_IOMMU VFIO VFIO_PCI
VHOST_NET TUN BRIDGE KVM_GUEST VIRTIO_PCI VIRTIO_BLK SCSI_VIRTIO VIRTIO_NET
DRM_VIRTIO_GPU VIRTIO_FS VBOXGUEST BLK_DEV_NVME SATA_AHCI BLK_DEV_SD
BLK_DEV_DM DM_CRYPT CRYPTO_XTS USB_XHCI_HCD USB_STORAGE USB_HID
EXT4_FS BTRFS_FS XFS_FS F2FS_FS VFAT_FS EXFAT_FS NTFS3_FS FUSE_FS
EROFS_FS AUTOFS_FS NFS_FS CIFS 9P_FS ISO9660_FS UDF_FS OVERLAY_FS
FS_ENCRYPTION FS_VERITY QUOTA FANOTIFY
BINFMT_ELF BINFMT_SCRIPT BINFMT_MISC UTS_NS IPC_NS
CGROUPS CGROUP_DEVICE CGROUP_FREEZER CGROUP_CPUACCT CGROUP_SCHED
FAIR_GROUP_SCHED CFS_BANDWIDTH CGROUP_PIDS CGROUP_BPF CGROUP_PERF
MEMCG CPUSETS BLK_CGROUP PSI CHECKPOINT_RESTORE
SECURITY SECURITYFS SECURITY_APPARMOR SECURITY_SELINUX
SECURITY_LANDLOCK SECURITY_YAMA AUDIT AUDITSYSCALL
DRM_I915 DRM_XE DRM_AMDGPU DRM_NOUVEAU SND_HDA_INTEL
CFG80211 MAC80211 IWLWIFI BT R8169 E1000E WIREGUARD
NAMESPACES USER_NS NET_NS CGROUPS VETH NF_TABLES BPF_SYSCALL SECCOMP
""".split()
KVM_MODULES = ("KVM", "KVM_INTEL", "KVM_AMD")
FORBIDDEN = ("X86_NATIVE_CPU", "LOCALVERSION_AUTO", "DEBUG_INFO", "DEBUG_INFO_BTF", "PROTECTED_KVM")
ASSIGN = re.compile(r'CONFIG_(\w+)=(.*)')
UNSET = re.compile(r'# CONFIG_(\w+) is not set')


def read(path):
    result = {}
    for number, line in enumerate(path.read_text().splitlines(), 1):
        m, off = ASSIGN.fullmatch(line), UNSET.fullmatch(line)
        if m:
            key, value = m.groups()
        elif off:
            key, value = off[1], "n"
        elif not line.strip() or line.startswith("#"):
            continue
        else:
            raise SystemExit(f"{path}:{number}: malformed Kconfig assignment")
        if key in result:
            raise SystemExit(f"{path}:{number}: duplicate CONFIG_{key}")
        result[key] = value
    return result


def merge(seed, requested, release, output):
    values = read(seed)
    if values.get("X86_64") != "y" or len(values) < 4000:
        raise SystemExit("Expected the full distribution x86_64 kernel config")
    for key, value in requested.items():
        # Keep existing built-in drivers built in. Standard KVM host support
        # remains modular, with both vendor backends available for detection.
        if value == "m" and values.get(key) == "y" and key not in KVM_MODULES:
            continue
        values[key] = value
    values["LOCALVERSION"] = f'"-novae-{release}"'
    output.write_text("".join(
        f"# CONFIG_{k} is not set\n" if v == "n" else f"CONFIG_{k}={v}\n"
        for k, v in values.items()
    ))


def audit(values, requested, release):
    errors = []
    for key in REQUIRED:
        if values.get(key) not in ("m", "y"):
            errors.append(f"required CONFIG_{key} is disabled")
    for key in KVM_MODULES:
        if values.get(key) != "m":
            errors.append(f"CONFIG_{key} must be a standard KVM module")
    if values.get("PROTECTED_KVM", "n") in ("m", "y"):
        errors.append("CONFIG_PROTECTED_KVM must be disabled; Novae targets standard x86-64 KVM")
    for key in FORBIDDEN:
        if values.get(key) in ("m", "y"):
            errors.append(f"unexpected CONFIG_{key}")
    if values.get("LOCALVERSION") != f'"-novae-{release}"':
        errors.append("kernel release suffix mismatch")
    for key, value in requested.items():
        if value in ("m", "y") and values.get(key) not in ("y", "m") and key not in REQUIRED:
            print(f"Optional request CONFIG_{key} unavailable in resolved Kconfig", file=sys.stderr)
    if errors:
        raise SystemExit("Novae kernel configuration failed:\n  " + "\n  ".join(errors))
    print(f"Checked {len(REQUIRED)} required options, both KVM backends and the Novae release.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fragment", type=Path)
    parser.add_argument("config", type=Path)
    parser.add_argument("release", type=int)
    parser.add_argument("--seed", type=Path, help="write the merged input instead of auditing")
    args = parser.parse_args()
    fragment = read(args.fragment)
    if args.seed:
        merge(args.seed, fragment, args.release, args.config)
    else:
        audit(read(args.config), fragment, args.release)


if __name__ == "__main__":
    main()

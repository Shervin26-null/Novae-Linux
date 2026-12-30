# Novae kernel capability expansion

This update expands the kernel configuration for general-purpose Linux workloads:

- execution formats and container primitives: ELF/script/binfmt_misc, namespaces,
  mount namespace support, cgroups v1/v2 controllers, PSI and checkpoint/restore;
- security: AppArmor, SELinux, Landlock, Yama, TOMOYO, Smack, audit, IMA/EVM
  and supporting security interfaces;
- container networking: bridge/veth, VLAN, VXLAN, Geneve, macvlan/ipvlan,
  conntrack, nftables, iptables compatibility, tunnels and WireGuard;
- additional storage, bus, monitoring, removable-device, media, CAN, PPP,
  MTD, NFC, RF-kill and USB gadget support.

The kernel does not itself install `chroot`, Docker, Podman, Kubernetes,
AppArmor/SELinux policy packages, firewall rules, CNI plugins, or binfmt
handlers. Those require userspace packages and configuration. Kernel support
does not mean every requested driver is available in every upstream kernel;
the actual `olddefconfig` result and runtime hardware tests remain authoritative.

Validation in this environment:
- `python3 kernel/tests/test_kernel.py`: passed (6 tests).
- `bash scripts/validate.sh`: passed.
- `makepkg`, full kernel compilation, QEMU boot, and physical KVM/driver tests:
  not run in this environment.

# Novae Drivers

The Plasma launcher runs `novae-drivers`. For a read-only text report use `novae-drivers --report`. No hardware identifiers are sent to a discovery service. The first scan reads local PCI and USB sysfs entries, driver bindings, display and keyboard LED interfaces, CPU information, installed packages and accessible firmware errors from the current boot.

## Understanding the results

- Ethernet and Wi-Fi adapters generally use kernel modules. The app checks the active driver and can resolve unbound PCI aliases using kmod. It never forces a module load or replaces a working kernel driver. An unbound controller can be disabled or deliberately unconfigured. A vendor firmware match is a suggestion. The app raises the priority if an unbound device coincides with a matching missing-firmware message.
- The GPU rules cover Mesa, Intel and Radeon Vulkan and NVIDIA Open DKMS. A working Nouveau configuration makes the NVIDIA change optional. The DKMS option checks the supported device and subsystem numbers, installed Novae headers, the running kernel build directory, conflicting modules and live-media state. Confirm kernel compatibility and Secure Boot signing before switching. Verify the DKMS build before rebooting. Legacy or mixed-generation setups may need manual support.
- OpenRGB suggestions use USB device numbers. An SMBus interface can make optional RAM or motherboard lighting possible. It cannot prove a particular memory kit supports RGB. Drivers never probes memory registers or writes I²C devices. The keyboard and panel suggestions use brightnessctl when the kernel exposes a compatible interface. Color and brightness are separate capabilities.
- Detection also covers Bluetooth packages, selected audio firmware, microcode and guest utilities. No database can identify every proprietary, disconnected or disabled device. Unknown hardware receives no speculative third-party driver.
- Packages are never preselected. Selecting a shared dependency updates each matching row. The privileged helper accepts only compiled package names and invokes pacman with fixed arguments. Admin authorization and pacman confirmation are separate. A full update may change unrelated packages. A completed transaction still requires checking the device after reboot.

## Maintaining the offline tables

The numerical identifiers in `hardware.hpp` come from the [NVIDIA 620.85.02 compatible GPU table](https://github.com/NVIDIA/open-gpu-kernel-modules/blob/620.85.02/README.md#compatible-gpus) and `60-openrgb.rules` in [OpenRGB](https://openrgb.org/) 1.1. The source generator retains subsystem-specific entries. To update the tables, supply local copies of both files to `python3 update-ids.py NVIDIA-README.md 60-openrgb.rules` inside this directory, review the differences, update PKGBUILD digests and regenerate `.SRCINFO`.

The tests create disposable sysfs fixtures. The screenshot uses the same Qt window and fixture data. The production executable scans only the current system. Run `make check` for the C++ tests on a matching Qt build host. The standalone Actions job runs them automatically and checks the package names against the configured repositories.

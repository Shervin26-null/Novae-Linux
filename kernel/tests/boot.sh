#!/usr/bin/env bash
# Boot the packaged bzImage without exposing any host disks or requiring KVM.
set -Eeuo pipefail
image=${1:?packaged bzImage}
release=${2:?kernel release}
scratch=${3:?scratch directory}
mkdir -p "$scratch/root"
gcc -Wall -Wextra -O2 -static -s "$(dirname "$0")/boot-init.c" -o "$scratch/root/init"
(cd "$scratch/root" && printf 'init\n' | cpio --quiet -o -H newc) > "$scratch/boot.cpio"
timeout -k 10s 180s qemu-system-x86_64 \
    -accel tcg -cpu max -smp 2 -m 1024 -no-reboot \
    -nodefaults -display none -monitor none -serial stdio -nic none \
    -kernel "$image" -initrd "$scratch/boot.cpio" \
    -append 'console=ttyS0,115200 rdinit=/init panic=1' 2>&1 | tee "$scratch/serial.log"
tr -d '\r' < "$scratch/serial.log" | grep -Fx "NOVAE_BOOT_OK $release" ||
    { echo "QEMU failed to reach userspace on $release" >&2; exit 1; }

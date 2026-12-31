#!/usr/bin/env bash
# makepkg must never run as root. The preceding job step installs the toolchain.
set -Eeuo pipefail
trap 'rc=$?; echo "Novae package build failed on line $LINENO (exit $rc)" >&2; exit "$rc"' ERR
(( EUID != 0 )) || { echo "Use the unprivileged build account." >&2; exit 1; }
: "${PKGDEST:?package directory required}"
work=$1
root=$2
python3 "$root/kernel/tests/test_kernel.py"
# Use the same user and mount for configuration, compilation and reporting.
: "${CCACHE_DIR:?kernel compiler cache required}"
[[ -w "$CCACHE_DIR" && -x "$CCACHE_DIR" ]] || {
    echo "Cannot write to the compiler cache at $CCACHE_DIR" >&2
    exit 1
}
ccache --version
bash "$root/kernel/tests/check-ccache.sh"
echo "Kernel cache: $(ccache --get-config cache_dir), limit $(ccache --get-config max_size)"
ccache --zero-stats
report_cache() {
    echo 'Kernel compilation statistics for this run'
    ccache --show-stats
}
trap report_cache EXIT
for package in linux-novae-firmware linux-novae; do
    cd "$work/$package"
    makepkg --printsrcinfo > "$work/$package.srcinfo"
    mapfile -t makedeps < <(awk '$1 == "makedepends" {print $3}' "$work/$package.srcinfo")
    if (( ${#makedeps[@]} )); then pacman -T -- "${makedeps[@]}"; fi
    makepkg --noconfirm --nodeps
done
# A cold build may have zero hits. Zero cacheable requests indicates that
# the actual kernel build bypassed ccache (or used the wrong directory).
ccache --print-stats | awk '
    $1 == "direct_cache_hit" || $1 == "preprocessed_cache_hit" || $1 == "cache_miss" { calls += $2 }
    END { exit (calls == 0) }
' || { echo "Kernel compilation did not use the mounted ccache" >&2; exit 1; }
report_cache
trap - EXIT
cd "$PKGDEST"
# Keep the extracted packages, external module and QEMU probe out of the build cache.
test_work=$(mktemp -d "$PKGDEST/.kernel-tests.XXXXXXXX")
trap 'rm -rf -- "$test_work"' EXIT
bash "$root/kernel/test-packages.sh" "$test_work" "$PKGDEST"
release=$(<kernel.release)
bash "$root/kernel/tests/boot.sh" "$test_work/test-root/usr/lib/modules/$release/vmlinuz" "$release" "$test_work/qemu"
sha256sum ./*.pkg.tar.zst kernel.config kernel.release build-inputs > SHA256SUMS
bash "$root/kernel/check-bundle.sh" "$PKGDEST"

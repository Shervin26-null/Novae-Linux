#!/usr/bin/env bash
# Runs only in the dedicated, disposable archlinux:latest kernel job.
set -Eeuo pipefail
trap 'rc=$?; echo "Novae kernel build failed on line $LINENO (exit $rc)" >&2; exit "$rc"' ERR
cd "$(dirname "$0")/.."
root=$PWD
out="$root/work/kernel-packages"
scratch="$root/work/kernel-build"
(( EUID == 0 )) || { echo 'Start the Arch container as root for dependency installation.' >&2; exit 1; }
[[ ${GITHUB_ACTIONS:-} == true && $root == /work ]] || { echo 'Expected the Actions container at /work.' >&2; exit 1; }
: "${SOURCE_DATE_EPOCH:?CI must provide the source commit timestamp}"
umask 022
# Keep transient package downloads off the runner during compilation.
install -d "$root/work"
cache=$(mktemp -d "$root/work/kernel-cache.XXXXXXXX")
chmod 0755 "$cache"
pacman -Syu --cachedir "$cache" --noconfirm --needed base-devel bc cpio diffutils gettext kmod libelf linux-headers \
    openssl pahole perl python python-yaml qemu-system-x86 ccache rust rust-bindgen rust-src tar xxhash xz zlib zstd
rm -rf -- "$cache"
useradd --create-home --user-group novae-builder
install -d -o novae-builder -g novae-builder "$scratch/linux-novae" "$scratch/linux-novae-firmware" "$out"
cp -a kernel/linux-novae/. "$scratch/linux-novae/"
cp -a kernel/linux-novae-firmware/. "$scratch/linux-novae-firmware/"
chown -R novae-builder:novae-builder "$scratch"
if [[ -n "${CCACHE_DIR:-}" ]]; then
    chmod 0777 "$CCACHE_DIR"
    ccache --set-config=max_size=3G
fi
df -h /work
# makepkg is unprivileged. Its build dependencies have been installed above.
# Runtime-only firmware belongs in the ISO, not in this build container.
runuser -u novae-builder -- env SOURCE_DATE_EPOCH="$SOURCE_DATE_EPOCH" \
    MAKEFLAGS="-j$(nproc)" PKGDEST="$out" bash "$root/kernel/make-packages.sh" "$scratch" "$root"

# Allow the GitHub Actions runner to archive the persistent build cache.
chmod -R a+rX "$scratch" "$HOME/.cache/ccache" 2>/dev/null || true

ls -lh "$out"

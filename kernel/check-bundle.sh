#!/usr/bin/env bash
# Verify the transfer between the kernel and ISO jobs before repo-add.
set -Eeuo pipefail
cd "${1:?kernel package directory}"
for data in kernel.config kernel.release build-inputs; do
    [[ -s $data ]] && grep -Fxq "$(sha256sum "$data")" SHA256SUMS ||
        { echo "Missing or corrupt kernel metadata: $data" >&2; exit 1; }
done
sha256sum --strict -c SHA256SUMS
shopt -s nullglob
files=(*.pkg.tar.zst)
(( ${#files[@]} == 3 )) || { echo 'Expected three kernel packages.' >&2; exit 1; }
declare -A versions=()
for file in "${files[@]}"; do
    grep -Fxq "$(sha256sum "./$file")" SHA256SUMS || { echo "Missing checksum entry for $file" >&2; exit 1; }
    info=$(pacman -Qp -- "$file")
    read -r name version <<< "$info"
    case "$name" in
        linux-novae|linux-novae-headers|linux-novae-firmware) versions["$name"]=$version ;;
        *) echo "Unexpected kernel package $name" >&2; exit 1 ;;
    esac
done
[[ ${#versions[@]} == 3 && ${versions[linux-novae]} == "${versions[linux-novae-headers]}" ]] ||
    { echo 'Incomplete package set or a header version mismatch' >&2; exit 1; }
version=${versions[linux-novae]}
kernel_version=${version%-*}
[[ $kernel_version =~ ^[0-9]+\.[0-9]+$ ]] && kernel_version+=.0
expected_release="${kernel_version}-novae-${version##*-}"
[[ $(<kernel.release) == "$expected_release" ]] ||
    { echo "Kernel release mismatch: expected $expected_release, got $(<kernel.release)" >&2; exit 1; }
echo "Kernel bundle verified for $(<kernel.release)"

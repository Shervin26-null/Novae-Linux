#!/usr/bin/env bash
# Test the files inside makepkg's actual outputs after the source tree is gone.
set -Eeuo pipefail
trap 'echo "Kernel package test failed on line $LINENO" >&2' ERR
work=${1:?scratch directory}
cd "${2:?kernel packages}"
tree="$work/test-root"
mkdir -p "$tree"
ln -s usr/lib "$tree/lib"
for pkg in ./*.pkg.tar.zst; do
    bsdtar -xf "$pkg" -C "$tree" usr
done
shopt -s nullglob
images=("$tree"/usr/lib/modules/*/vmlinuz)
(( ${#images[@]} == 1 ))
dir=${images[0]%/*}
release=${dir##*/}
[[ $release == *-novae-* && $(<"$dir/pkgbase") == linux-novae ]]
[[ -s $dir/vmlinuz && -s $dir/build/Module.symvers && -x $dir/build/scripts/mod/modpost ]]
[[ $(<"$dir/build/include/config/kernel.release") == "$release" ]]
[[ -s $tree/usr/share/linux-novae/firmware-packages ]]
cmp "$tree/usr/share/linux-novae/config" "$dir/build/.config"
if find "$tree" -name 'signing_key.pem' -print -quit | grep -q .; then
    echo 'Refusing to ship a signing key.' >&2
    exit 1
fi
depmod -b "$tree" "$release"
for module in kvm kvm_intel kvm_amd; do
    vermagic=$(modinfo -b "$tree" -k "$release" -F vermagic "$module")
    [[ ${vermagic%% *} == "$release" ]]
    [[ -n $(modinfo -b "$tree" -k "$release" -F signer "$module") ]]
    echo "$module is packaged, signed and matches $release"
done

# An external module needs generated files and symbol versions, not just UAPI headers.
testdir="$work/external-module"
mkdir -p "$testdir"
printf '%s\n' 'obj-m := novae_probe.o' > "$testdir/Makefile"
cat > "$testdir/novae_probe.c" <<'C'
#include <linux/module.h>
static int __init novae_probe_init(void) { return 0; }
static void __exit novae_probe_exit(void) {}
module_init(novae_probe_init);
module_exit(novae_probe_exit);
MODULE_LICENSE("GPL");
C
make -s -C "$dir/build" M="$testdir" modules
vermagic=$(modinfo -F vermagic "$testdir/novae_probe.ko")
[[ ${vermagic%% *} == "$release" ]]
printf '%s\n' "$release" > kernel.release
cp "$dir/build/.config" kernel.config
cp "$tree/usr/share/linux-novae/build-inputs" .
echo "External module built against the packaged headers for $release"

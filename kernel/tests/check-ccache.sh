#!/usr/bin/env bash
# Exercise the real recipe against two tiny translation units. Isolate test
# objects and counters from the persistent kernel cache.
set -Eeuo pipefail
here=$(cd "$(dirname "$0")" && pwd)
source "$here/../linux-novae/PKGBUILD"
srcdir=$(mktemp -d)
trap 'rm -rf -- "$srcdir"' EXIT
export CCACHE_DIR="$srcdir/cache"
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-1}
mkdir -p "$srcdir/linux-$pkgver" "$CCACHE_DIR"
cd "$srcdir/linux-$pkgver"
cat > Makefile <<'MAKE'
CC = gcc
HOSTCC = gcc
.PHONY: bzImage modules
bzImage:
	$(CC) -c target.c -o target.o
modules:
	$(HOSTCC) -c host.c -o host.o
MAKE
printf 'int target(void) { return 1; }\n' > target.c
printf 'int host(void) { return 2; }\n' > host.c
echo 'Checking ccache with the kernel recipe and two small C files'
build >/dev/null
mv target.o target.first
mv host.o host.first
ccache --zero-stats
build >/dev/null
cmp target.first target.o
cmp host.first host.o
ccache --show-stats
ccache --print-stats | awk '
    $1 == "direct_cache_hit" || $1 == "preprocessed_cache_hit" { hits += $2 }
    END { exit (hits != 2) }
' || { echo "Expected two ccache hits for the repeated compile" >&2; exit 1; }

printf 'int target(void) { return 3; }\n' > target.c
build >/dev/null
if cmp -s target.first target.o; then
    echo "Changed source produced a stale object" >&2
    exit 1
fi
cmp host.first host.o
echo "ccache passed the repeat and changed-source tests"

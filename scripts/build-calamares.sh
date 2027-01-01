#!/usr/bin/env bash
# Called as novae-builder. Keep the final installer separate from pacman's
# shared download cache so the local repository always gets the chosen file.
set -Eeuo pipefail
(( EUID != 0 )) || { echo 'Calamares must be built as novae-builder' >&2; exit 1; }
script=$(realpath "$0")
cache=${2:?absolute cache directory}
cd "${1:?Calamares AUR checkout}"
export PKGDEST="$PWD"
export SRCDEST="$cache/sources"
export CCACHE_DIR="$cache/ccache" CCACHE_MAXSIZE=512M CCACHE_COMPILERCHECK=content
export CMAKE_C_COMPILER_LAUNCHER=ccache CMAKE_CXX_COMPILER_LAUNCHER=ccache
revision=$(git rev-parse HEAD)
# Enable only the Qt Widgets chooser. Keep the optional QML variant skipped.
# The resulting recipe is included in the cache fingerprint below.
sed -i -E '/^[[:space:]]*packagechooser[[:space:]]*$/d' PKGBUILD
has_chooser() {
    local entries
    entries=$(bsdtar -tf "$1") || return 1
    grep -Eq '(^|/)calamares/modules/packagechooser/module.desc$' <<<"$entries" &&
        grep -Eq '(^|/)calamares/modules/packagechooser/[^/]+\.so$' <<<"$entries"
}
# A package update can change a download while retaining its old filename.
if [[ ! -f $cache/revision || $(<"$cache/revision") != "$revision" ]]; then
    rm -rf -- "$SRCDEST"
fi
mkdir -p "$SRCDEST" "$CCACHE_DIR"
printf '%s\n' "$revision" > "$cache/revision"

# Install current build dependencies, verify the sources and run prepare().
# The working tree is fresh on every run, even if the package can be reused.
prepare_calamares() {
    makepkg --syncdeps --noconfirm --cleanbuild --nobuild
}

# Retry transient upstream download failures without discarding valid sources.
for attempt in 1 2 3 4 5; do
    if prepare_calamares; then
        break
    fi

    if (( attempt == 5 )); then
        echo "ERROR: Calamares preparation failed after 5 attempts." >&2
        exit 1
    fi

    echo "Calamares preparation failed; retrying in $((attempt * 5)) seconds (attempt $((attempt + 1))/5)." >&2
    sleep "$((attempt * 5))"
done

# Include toolchain and library versions plus the prepared source contents.
# Normalizing tar metadata avoids misses caused by fresh extraction times.
key=$(
    {
        printf '%s\n' "$revision" "$(uname -m)"
        sha256sum "$script" PKGBUILD /etc/makepkg.conf
        if [[ -d /etc/makepkg.conf.d ]]; then
            find /etc/makepkg.conf.d -type f -print0 | LC_ALL=C sort -z | xargs -0r sha256sum
        fi
        LC_ALL=C pacman -Q | LC_ALL=C sort
        tar --sort=name --mtime=@0 --owner=0 --group=0 --format=gnu -cf - src
    } | sha256sum | cut -d' ' -f1
)
runtime="$cache/runtime"
shopt -s nullglob
if [[ -f $runtime/inputs && $(<"$runtime/inputs") == "$key" ]]; then
    for pkg in "$runtime"/calamares-*.pkg.tar.*; do
        [[ $pkg != *.sig ]] || continue
        [[ -f $runtime/digest && ! -L $pkg ]] || continue
        [[ $(sha256sum "$pkg" | cut -d' ' -f1) == "$(<"$runtime/digest")" ]] || continue
        [[ $(pacman -Qqp "$pkg") == calamares ]] || continue
        has_chooser "$pkg" || continue
        cp -- "$pkg" "$PKGDEST/"
        echo "Reusing verified Calamares package: ${pkg##*/}"
        exit 0
    done
fi

echo 'Building Calamares with the C and C++ compiler cache'
/usr/bin/ccache --zero-stats
trap 'ccache --show-stats' EXIT
# Reuse the sources that makepkg just verified and prepared above.
makepkg --syncdeps --noconfirm --noextract
for pkg in "$PKGDEST"/calamares-*.pkg.tar.*; do
    [[ $pkg != *.sig ]] || continue
    [[ $(pacman -Qqp "$pkg") == calamares ]] || continue
    has_chooser "$pkg" || { echo "Calamares lacks the packagechooser plugin. Check SKIP_MODULES." >&2; exit 1; }
    rm -rf -- "$runtime"
    mkdir -p "$runtime"
    cp -- "$pkg" "$runtime/"
    sha256sum "$pkg" | cut -d' ' -f1 > "$runtime/digest"
    printf '%s\n' "$key" > "$runtime/inputs"
    exit 0
done
echo 'No Calamares runtime package was produced' >&2
exit 1

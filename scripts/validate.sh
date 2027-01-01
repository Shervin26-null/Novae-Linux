#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
fail() { echo "VALIDATION ERROR: $*" >&2; exit 1; }

bash -n profile/profiledef.sh || fail "shell syntax: profile/profiledef.sh"
while IFS= read -r -d '' script_file; do
    bash -n "$script_file" || fail "shell syntax: $script_file"
done < <(find scripts branding/grub branding/desktop profile/airootfs packages overlay kernel -type d \
    \( -name src -o -name pkg \) -prune -o -type f \
    \( -name '*.sh' -o -name 'PKGBUILD' -o -name '*.preset' -o -name 'novae-identity' \
    -o -path '*/usr/bin/novae-*' -o -path '*/mkinitcpio.conf.d/*.conf' \
    -o \( -path '*/lib/novae-installer/*' ! -name live-packages \) \) -print0)
bash scripts/check-hooks.sh || fail "initramfs hook regression"
python3 scripts/check-devtools.py || fail "DevTools checks"
python3 scripts/check-drivers.py || fail "Drivers checks"
python3 scripts/check-welcome.py || fail "Welcome checks"
python3 scripts/check-flamewall.py || fail "Flamewall checks"
python3 scripts/check-nterm.py || fail "nterm integration checks"
python3 scripts/check-overlay.py || fail "overlay checks"
python3 kernel/tests/test_kernel.py || fail "kernel integration tests"

python3 - <<'PY'
import ast
import json
import os
import pathlib
import struct
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import yaml

root = pathlib.Path(".")
EXCLUDED_DIRS = {
    ".git", "__pycache__", ".pytest_cache", ".mypy_cache", ".ruff_cache",
    ".cache", "node_modules", "work", "out", "dist", "build", "pkg", "src",
    "target", "target-root", "novae-repo", "vendor", "third_party",
}

def source_files(suffixes):
    # Recursively scan project sources, pruning generated and vendored trees.
    for current, dirs, files in os.walk(root, followlinks=False):
        dirs[:] = [d for d in dirs if d not in EXCLUDED_DIRS
                   and not (pathlib.Path(current) / d).is_symlink()]
        for name in files:
            p = pathlib.Path(current) / name
            if p.suffix.lower() in suffixes and not p.is_symlink():
                yield p

def strip_jsonc(source):
    # Strip // and /* */ comments while preserving quoted strings and newlines.
    out, i, in_string, escaped = [], 0, False, False
    while i < len(source):
        ch = source[i]
        nxt = source[i + 1] if i + 1 < len(source) else ""
        if in_string:
            out.append(ch)
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == '"':
                in_string = False
            i += 1
            continue
        if ch == '"':
            in_string = True
            out.append(ch)
            i += 1
            continue
        if ch == "/" and nxt == "/":
            i += 2
            while i < len(source) and source[i] not in "\r\n":
                i += 1
            continue
        if ch == "/" and nxt == "*":
            i += 2
            while i < len(source) and source[i:i+2] != "*/":
                if source[i] in "\r\n":
                    out.append(source[i])
                i += 1
            if i >= len(source):
                raise ValueError("unterminated block comment")
            i += 2
            continue
        out.append(ch)
        i += 1

    text = "".join(out)
    out, i, in_string, escaped = [], 0, False, False
    while i < len(text):
        ch = text[i]
        if in_string:
            out.append(ch)
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == '"':
                in_string = False
            i += 1
            continue
        if ch == '"':
            in_string = True
            out.append(ch)
            i += 1
            continue
        if ch == ",":
            j = i + 1
            while j < len(text) and text[j].isspace():
                j += 1
            if j < len(text) and text[j] in "}]":
                i += 1
                continue
        out.append(ch)
        i += 1
    return "".join(out)

# Self-test JSONC handling with the same comment style as Fastfetch presets.
fixture = r'''
{
  "logo": {"type": "small"},
  "modules": ["title", "os", "kernel", "memory",
              "colors" // Fastfetch-style comment
  ],
  /* block comment */
  "options": {
    "url": "https://example.invalid/a//b/*not-comment*/",
    "enabled": true,
  },
}
'''
parsed = json.loads(strip_jsonc(fixture))
assert parsed["modules"][-1] == "colors"
assert parsed["options"]["url"] == "https://example.invalid/a//b/*not-comment*/"
try:
    json.loads(strip_jsonc('{"bad": }'))
except json.JSONDecodeError:
    pass
else:
    raise SystemExit("JSONC self-test failed to reject malformed input")

ast.parse(pathlib.Path("scripts/patch-grub.py").read_text())
grub_fixture = '''set default=archlinux
# Use graphics-mode output
if loadfont "${prefix}/fonts/unicode.pf2" ; then
    insmod all_video
    set gfxmode="auto"
    terminal_input console
    terminal_output console
fi
menuentry "Arch Linux install medium (%ARCH%, ${archiso_platform})" --id archlinux {
    linux /%INSTALL_DIR%/boot/%ARCH%/vmlinuz-linux archisosearchuuid=%ARCHISO_UUID%
    initrd /%INSTALL_DIR%/boot/%ARCH%/initramfs-linux.img
}
menuentry "Arch Linux install medium with speakup screen reader (%ARCH%, ${archiso_platform})" --hotkey s --id archlinux-accessibility {
    linux /%INSTALL_DIR%/boot/%ARCH%/vmlinuz-linux accessibility=on
}
'''
with tempfile.TemporaryDirectory() as td:
    cfg = pathlib.Path(td) / "grub.cfg"
    cfg.write_text(grub_fixture)
    patch = ["python3", "scripts/patch-grub.py", str(cfg)]
    subprocess.run(patch, check=True)
    patched = cfg.read_text()
    subprocess.run(patch, check=True)
    if patched != cfg.read_text() or "Arch Linux" in patched:
        raise SystemExit("GRUB patch must be idempotent and remove upstream titles")
    for item in ('terminal_output gfxterm', '/boot/grub/themes/novae/theme.txt',
                 '"Start Novae Linux" --id archlinux',
                 '"Start with screen reader" --hotkey s --id archlinux-accessibility',
                 'novae-18.pf2', 'novae-20.pf2'):
        if item not in patched:
            raise SystemExit(f"GRUB patch omitted {item}")
    def commands(config):
        return [line for line in config.splitlines() if line.strip().startswith(("linux ", "initrd "))]
    if commands(grub_fixture) != commands(patched):
        raise SystemExit("GRUB theme patch changed boot commands")

theme_dir = pathlib.Path("packages/novae-branding/payload/usr/share/grub/themes/novae")
if (theme_dir/"theme.txt").read_bytes() != pathlib.Path("branding/grub/theme.txt").read_bytes():
    raise SystemExit("Packaged GRUB theme is stale. Run scripts/sync-branding.sh")
for style in ("row", "focus"):
    for v, height in (("n", 9), ("", 28), ("s", 9)):
        for h, width in (("w", 24), ("", 8), ("e", 40)):
            tile = theme_dir / f"{style}_{v+h or 'c'}.png"
            if struct.unpack(">IIBB", tile.read_bytes()[16:26]) != (width, height, 8, 6):
                raise SystemExit(f"Incorrect size or format for GRUB control {tile}")
if not (theme_dir/"footer.png").is_file():
    raise SystemExit("Missing GRUB footer")
defaults = yaml.safe_load(pathlib.Path("branding/calamares/config/modules/grubcfg.conf").read_text())["defaults"]
if ('set gfxmode="' + defaults['GRUB_GFXMODE'] + '"') not in patched:
    raise SystemExit("Live and installed GRUB display modes differ")
if defaults["GRUB_THEME"] != "/usr/share/grub/themes/novae/theme.txt":
    raise SystemExit("Calamares must select the packaged GRUB theme")

for p in source_files({".json"}):
    try:
        json.loads(p.read_text(encoding="utf-8"))
    except Exception as e:
        raise SystemExit(f"Invalid JSON {p}: {e}")

for p in source_files({".jsonc"}):
    try:
        json.loads(strip_jsonc(p.read_text(encoding="utf-8")))
    except Exception as e:
        raise SystemExit(f"Invalid JSONC {p}: {e}")

# Only source-tree SVGs are checked. work/ contains extracted upstream sources
# (including Calamares) and is intentionally pruned above.
for p in source_files({".svg"}):
    try:
        ET.parse(p)
    except Exception as e:
        raise SystemExit(f"Invalid source SVG {p}: {e}")

yaml_files = [
    pathlib.Path(".github/workflows/build-iso.yml"),
    pathlib.Path("branding/calamares/config/settings.conf"),
    *pathlib.Path("branding/calamares/config/modules").glob("*.conf"),
    pathlib.Path("branding/calamares/config/branding/novae/branding.desc"),
    pathlib.Path("branding/calamares/config/modules/packagechooser.conf"),
    pathlib.Path("branding/calamares/config/modules/packages.conf"),
    pathlib.Path("branding/calamares/config/modules/desktop-setup.conf"),
]
for p in yaml_files:
    try:
        yaml.load(p.read_text(), Loader=yaml.BaseLoader)
    except Exception as e:
        raise SystemExit(f"Invalid YAML {p}: {e}")

for p in [pathlib.Path("themes/NovaeDark/NovaeDark.colors"),
          pathlib.Path("themes/NovaeLight/NovaeLight.colors")]:
    text = p.read_text()
    for key in ["[General]", "[Colors:View]", "[Colors:Window]",
                "[Colors:Selection]", "[WM]"]:
        if key not in text:
            raise SystemExit(f"{p} missing {key}")

for theme in ["NovaeDark", "NovaeLight"]:
    base = pathlib.Path("themes") / theme
    for p in [
        base / "plasma/desktoptheme" / theme / "metadata.json",
        base / "plasma/look-and-feel" / f"org.novae.{theme.lower()}" / "metadata.json",
        base / "aurorae/themes" / theme / "metadata.desktop",
        base / "aurorae/themes" / theme / "decoration.svg",
        base / "aurorae/themes" / theme / "close.svg",
        base / "aurorae/themes" / theme / "decorationbutton.svg",
    ]:
        if not p.is_file():
            raise SystemExit(f"Missing theme asset/metadata {p}")

brand = pathlib.Path("branding/calamares")
for p in [brand/"branding.desc", brand/"slideshow.qml",
          brand/"config/settings.conf", brand/"config/modules/unpackfs.conf"]:
    if not p.is_file():
        raise SystemExit(f"Missing Calamares source file {p}")

calamares_text = "".join(
    p.read_text(errors="ignore") for p in brand.rglob("*")
    if p.is_file() and not p.is_symlink()
)
if "pacstrap" in calamares_text:
    raise SystemExit("Calamares config must not run pacstrap")

settings = (brand/"config/settings.conf").read_text()
if settings.index("- luksbootkeyfile") > settings.index("- fstab"):
    raise SystemExit("luksbootkeyfile must run before fstab")

grubcfg = (brand/"config/modules/grubcfg.conf").read_text()
if 'GRUB_ENABLE_CRYPTODISK: "y"' not in grubcfg:
    raise SystemExit("GRUB cryptodisk support is missing from Calamares config")

release = pathlib.Path("packages/novae-release/os-release").read_text()
if "ID=novae" not in release or 'PRETTY_NAME="Novae Linux 0.1"' not in release:
    raise SystemExit("Novae os-release identity is incomplete")
if "ID_LIKE=arch" in release:
    raise SystemExit("Upstream branding must not be exposed through ID_LIKE")

print("Static content, theme metadata, YAML, JSON, JSONC, SVG, Python and Calamares validation passed.")
PY

for f in \
    packages/novae-branding/payload/usr/bin/novae-first-login \
    packages/novae-branding/payload/usr/bin/novae-theme \
    packages/novae-branding/payload/usr/bin/novae-apply-system-config \
    scripts/ci-build.sh scripts/sync-branding.sh
do
    [[ -x "$f" ]] || fail "not executable: $f"
done

if command -v makepkg >/dev/null 2>&1; then
    for package in packages/nterm packages/flamewall packages/novae-branding packages/novae-release packages/novae-calamares packages/novae-devtools packages/novae-drivers packages/novae-welcome kernel/linux-novae kernel/linux-novae-firmware; do
        if [[ "$EUID" -eq 0 ]]; then
            id novae-builder >/dev/null 2>&1 || {
                echo "ERROR: novae-builder user does not exist" >&2
                exit 1
            }
            (cd "$ROOT/$package" && runuser -u novae-builder -- makepkg --printsrcinfo >/dev/null)
        else
            (cd "$ROOT/$package" && makepkg --printsrcinfo >/dev/null)
        fi
    done
elif [[ "${NOVAE_BUILD_VALIDATION:-false}" == "true" ]]; then
    fail "makepkg is required in the build container"
else
    echo "makepkg unavailable. Package metadata checks will run in Actions."
fi

if [[ "${NOVAE_BUILD_VALIDATION:-false}" == "true" ]]; then
    for f in \
        packages/novae-branding/payload/usr/share/grub/themes/novae/background.png \
        packages/novae-branding/payload/usr/share/plymouth/themes/novae/background.png \
        packages/novae-branding/payload/usr/share/sddm/themes/novae/background.png \
        packages/novae-branding/payload/usr/share/wallpapers/Novae/contents/images/1920x1080.png \
        packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-logo.png \
        packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-icon.png \
        packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-installer.png
    do
        [[ -s "$f" ]] || fail "missing generated asset: $f"
    done
    staged=work/archiso-profile
    for f in grub/themes/novae/background.png grub/grub.cfg syslinux/splash.png \
        airootfs/usr/local/lib/novae-installer/prepare-target airootfs/etc/mkinitcpio.d/linux-novae.preset airootfs/usr/local/lib/novae-installer/check-kernel; do
        [[ -s $staged/$f ]] || fail "missing staged file: $f"
    done
    grub_assets=packages/novae-branding/payload/usr/share/grub/themes/novae
    for size in 18 20; do
        LC_ALL=C grep -aFq "Novae Regular $size" "$grub_assets/novae-$size.pf2" ||
            fail "GRUB font name mismatch for size $size"
    done
    diff -qr "$grub_assets" "$staged/grub/themes/novae" || fail "staged GRUB assets differ"
    grub-script-check branding/grub/grub.cfg
    bash kernel/boot-menus.sh "$staged/grub" "$staged/syslinux" check
    cmp kernel/check-system.sh "$staged/airootfs/usr/local/lib/novae-installer/check-kernel"
    cmp overlay/usr/local/lib/novae-installer/prepare-target "$staged/airootfs/usr/local/lib/novae-installer/prepare-target"
    [[ ! -e $staged/airootfs/opt/novae/novae-rootfs.squashfs ]] || fail "duplicate OS image"
fi

python3 scripts/check-desktops.py || fail "multi-desktop installer and branding checks"
echo 'Validation completed.'

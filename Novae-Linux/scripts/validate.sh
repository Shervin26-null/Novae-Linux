#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() { echo "VALIDATION ERROR: $*" >&2; exit 1; }

bash -n profile/profiledef.sh || fail "shell syntax: profile/profiledef.sh"
while IFS= read -r -d '' script; do bash -n "$script" || fail "shell syntax: $script"; done < <(find scripts profile/airootfs packages kitty -type f \( -name '*.sh' -o -name 'PKGBUILD' -o -path '*/novae-theme' -o -path '*/novae-first-login' -o -path '*/novae-apply-system-config' \) -print0)

python3 - <<'PY'
import ast, json, pathlib, xml.etree.ElementTree as ET
import yaml
root = pathlib.Path('.')
ast.parse(pathlib.Path('scripts/patch-grub.py').read_text())
import subprocess, tempfile
fixture='''set default=archlinux
# Use graphics-mode output
if loadfont "${prefix}/fonts/unicode.pf2" ; then
    insmod all_video
    set gfxmode="auto"
    terminal_input console
    terminal_output console
fi
menuentry "Arch Linux install medium" --id archlinux { }
'''
with tempfile.TemporaryDirectory() as td:
    cfg=pathlib.Path(td)/'grub.cfg'
    cfg.write_text(fixture)
    subprocess.run(['python3','scripts/patch-grub.py',str(cfg)],check=True)
    patched=cfg.read_text()
    if 'terminal_output gfxterm' not in patched or 'themes/novae/theme.txt' not in patched or 'Arch Linux' in patched:
        raise SystemExit('GRUB theme patch validation failed')
json_roots = [pathlib.Path('.github'), pathlib.Path('branding'), pathlib.Path('themes'),
              pathlib.Path('packages'), pathlib.Path('fastfetch'), pathlib.Path('profile')]
for base in json_roots:
    if not base.exists(): continue
    for p in base.rglob('*.json'):
        if p.is_symlink(): continue
        try: json.loads(p.read_text())
        except Exception as e: raise SystemExit(f'Invalid JSON {p}: {e}')
# Validate Novae-owned Fastfetch configs only. Do not recurse into generated
# work/target-root trees: upstream packages ship JSONC examples that are not
# Novae configuration and may use JSONC comments unsupported by json.loads().
jsonc_files = [
    pathlib.Path('fastfetch/config.jsonc'),
    pathlib.Path('packages/novae-branding/payload/usr/share/fastfetch/config.jsonc'),
    pathlib.Path('packages/novae-branding/payload/etc/skel/.config/fastfetch/config.jsonc'),
]
for p in jsonc_files:
    if not p.is_file(): raise SystemExit(f'Missing Novae Fastfetch config: {p}')
    try: json.loads(p.read_text())
    except Exception as e: raise SystemExit(f'Invalid Novae Fastfetch JSONC {p}: {e}')
for p in root.rglob('*.svg'):
    try: ET.parse(p)
    except Exception as e: raise SystemExit(f'Invalid SVG {p}: {e}')
yaml_files = [pathlib.Path('.github/workflows/build-iso.yml'), pathlib.Path('branding/calamares/config/settings.conf'), *pathlib.Path('branding/calamares/config/modules').glob('*.conf'), pathlib.Path('branding/calamares/config/branding/novae/branding.desc')]
for p in yaml_files:
    try: yaml.load(p.read_text(), Loader=yaml.BaseLoader)
    except Exception as e: raise SystemExit(f'Invalid YAML {p}: {e}')
for p in [pathlib.Path('themes/NovaeDark/NovaeDark.colors'), pathlib.Path('themes/NovaeLight/NovaeLight.colors')]:
    text=p.read_text()
    for key in ['[General]', '[Colors:View]', '[Colors:Window]', '[Colors:Selection]', '[WM]']:
        if key not in text: raise SystemExit(f'{p} missing {key}')
for theme in ['NovaeDark', 'NovaeLight']:
    base=pathlib.Path('themes')/theme
    for p in [base/'plasma/desktoptheme'/theme/'metadata.json', base/'plasma/look-and-feel'/f'org.novae.{theme.lower()}'/'metadata.json', base/'aurorae/themes'/theme/'metadata.desktop']:
        if not p.is_file(): raise SystemExit(f'Missing theme metadata {p}')
    for p in [base/'aurorae/themes'/theme/'decoration.svg', base/'aurorae/themes'/theme/'close.svg', base/'aurorae/themes'/theme/'decorationbutton.svg']:
        if not p.is_file(): raise SystemExit(f'Missing Aurorae artwork {p}')
brand=pathlib.Path('branding/calamares')
for p in [brand/'branding.desc', brand/'slideshow.qml', brand/'config/settings.conf', brand/'config/modules/unpackfs.conf']:
    if not p.is_file(): raise SystemExit(f'Missing Calamares source file {p}')
unpack=(brand/'config/modules/unpackfs.conf').read_text()
if '/opt/novae/novae-rootfs.squashfs' not in unpack: raise SystemExit('Calamares is not pointed at the embedded Novae rootfs')
calamares_text=''.join(p.read_text(errors='ignore') for p in brand.rglob('*') if p.is_file())
if 'pacstrap' in calamares_text: raise SystemExit('Calamares config must not run pacstrap')
settings=(brand/'config/settings.conf').read_text()
if settings.index('- luksbootkeyfile') > settings.index('- fstab'): raise SystemExit('luksbootkeyfile must run before fstab')
if 'GRUB_ENABLE_CRYPTODISK: "y"' not in (brand/'config/modules/grubcfg.conf').read_text(): raise SystemExit('GRUB cryptodisk support is missing from Calamares config')
# The live image and installed target must receive the same console keymap.
live_vconsole = pathlib.Path('profile/airootfs/etc/vconsole.conf')
package_vconsole = pathlib.Path('packages/novae-branding/payload/etc/vconsole.conf')
source_vconsole = pathlib.Path('branding/system/vconsole.conf')
for p in (live_vconsole, package_vconsole, source_vconsole):
    if not p.is_file(): raise SystemExit(f'Missing vconsole configuration: {p}')
if len({p.read_text() for p in (live_vconsole, package_vconsole, source_vconsole)}) != 1:
    raise SystemExit('Live, package and source vconsole configurations differ')
build_script = pathlib.Path('scripts/ci-build.sh').read_text()
if 'mkinitcpio -P -S autodetect' not in build_script:
    raise SystemExit('Target initramfs build must skip autodetect in the directory chroot')
if "-xattrs-exclude" not in build_script or "posix_acl_(access|default)" not in build_script:
    raise SystemExit('SquashFS must filter unsupported POSIX ACL xattrs explicitly')
release=pathlib.Path('packages/novae-release/os-release').read_text()
if 'ID=novae' not in release or 'PRETTY_NAME="Novae Linux 0.1"' not in release: raise SystemExit('Novae os-release identity is incomplete')
if 'ID_LIKE=arch' in release: raise SystemExit('Upstream branding must not be exposed through ID_LIKE')
print('Static content, theme metadata, YAML, JSON, SVG, Python and Calamares source validation passed.')
PY

for f in packages/novae-branding/payload/usr/bin/novae-first-login packages/novae-branding/payload/usr/bin/novae-theme packages/novae-branding/payload/usr/bin/novae-apply-system-config scripts/ci-build.sh scripts/sync-branding.sh; do [[ -x "$f" ]] || fail "not executable: $f"; done
if command -v makepkg >/dev/null 2>&1; then
  (cd packages/novae-branding && makepkg --printsrcinfo >/dev/null)
  (cd packages/novae-release && makepkg --printsrcinfo >/dev/null)
  (cd packages/novae-calamares && makepkg --printsrcinfo >/dev/null)
fi
if [[ "${NOVAE_BUILD_VALIDATION:-false}" == "true" ]]; then
  for f in \
    packages/novae-branding/payload/usr/share/grub/themes/novae/background.png \
    packages/novae-branding/payload/usr/share/plymouth/themes/novae/background.png \
    packages/novae-branding/payload/usr/share/sddm/themes/novae/background.png \
    packages/novae-branding/payload/usr/share/wallpapers/Novae/contents/images/1920x1080.png \
    packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-logo.png \
    packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-icon.png \
    packages/novae-calamares/payload/usr/share/calamares/branding/novae/novae-installer.png; do
      [[ -s "$f" ]] || fail "missing generated asset: $f"
  done
  [[ -s profile/airootfs/opt/novae/novae-rootfs.squashfs ]] || fail 'embedded target filesystem is missing'
fi
echo 'Validation completed.'

#!/usr/bin/python3
"""Materialize Novae's desktop templates in the target skeleton or user config."""
import os
from pathlib import Path
import re
import sys
import tempfile

SHARE = Path('/usr/share')
PALETTES = {
    'dark': dict(bg='#11111a', panel='#171721', card='#242432', fg='#f5f3fc',
                 muted='#b0aec6', edge='#423657', accent='#7142d5', highlight='#c4a4ff'),
    'light': dict(bg='#f7f7fc', panel='#f0eff7', card='#ffffff', fg='#201a35',
                  muted='#5c576d', edge='#dcd9e9', accent='#6131bc', highlight='#6131bc'),
}


def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.is_symlink():
        raise ValueError(f'Refusing to replace symlink {path}')
    if path.exists() and path.read_text() == content:
        return
    with tempfile.NamedTemporaryFile('w', dir=path.parent, delete=False) as f:
        f.write(content)
    os.chmod(f.name, path.stat().st_mode & 0o777 if path.exists() else 0o644)
    os.replace(f.name, path)


def merge(path, section, values):
    """Update only managed keys. Preserve comments, key case and other sections."""
    lines = path.read_text().splitlines() if path.exists() else []
    header = f'[{section}]'
    if header not in lines:
        lines.append(header)
    pos = lines.index(header) + 1
    pending = dict(values)
    while pos < len(lines) and not lines[pos].lstrip().startswith('['):
        key, sep, _ = lines[pos].partition('=')
        key = key.strip()
        if sep and key in values:
            lines[pos] = f'{key}={values[key]}'
            pending.pop(key, None)
        pos += 1
    lines[pos:pos] = [f'{k}={v}' for k, v in pending.items()]
    write(path, '\n'.join(lines) + '\n')


def ron_fields(base):
    # COSMIC exports multi-line records with four-space top-level fields.
    matches = list(re.finditer(r'^    (\w+): ', base, re.M))
    for n, match in enumerate(matches):
        end = matches[n+1].start() if n+1 < len(matches) else base.rindex(')')
        yield match[1], base[match.end():end].strip().removesuffix(',') + '\n'


def cosmic(root, mode):
    """Adapt the installed version's full Theme and Builder records, including
    accessibility colors, spacing and font defaults. Keep both modes distinct.
    """
    prefix = 'com.system76.Cosmic'
    for variant, colors in PALETTES.items():
        name = 'Novae' + variant.title()
        source = SHARE / 'cosmic' / f'{prefix}ThemeBundle.cosmic-{variant}'
        bundle = root / f'{prefix}ThemeBundle.novae-{variant}'
        def part(kind, version):
            return (Path(f'{source}.{kind}') / version / 'base').read_text()
        theme, builder = part('Theme', 'v2'), part('Builder', 'v2')
        background = part('Background', 'v1')
        accent = colors['highlight'].upper()
        overrides = dict(bg_color='bg', primary_container_bg='panel',
                         secondary_container_bg='card', neutral_tint='edge',
                         text_tint='fg', accent='highlight', window_hint='highlight')
        for field, role in overrides.items():
            value = colors[role].upper() + 'FF'
            builder = re.sub(rf'^    {field}: .+,$', f'    {field}: Some("{value}"),', builder, flags=re.M)
        # Match the actual exported surface colors. Keep alpha channels intact.
        for field, role in (('background', 'bg'), ('primary', 'panel'),
                            ('secondary', 'card'), ('accent', 'highlight')):
            match = re.search(rf'^    {field}: \(\s*base: "(#[0-9A-F]{{6}})', theme, re.M)
            if not match:
                raise ValueError(f'Unsupported COSMIC theme field {field}')
            theme = theme.replace(match[1], colors[role].upper())
        theme = re.sub(r'^    window_hint: .+,$', f'    window_hint: Some("{accent}FF"),', theme, flags=re.M)
        wallpaper = f'/usr/share/backgrounds/novae/novae-wallpaper-{variant}.webp'
        background, count = re.subn(r'source: Path\("[^"]*"\)', f'source: Path("{wallpaper}")', background)
        if count != 1:
            raise ValueError('Unsupported COSMIC wallpaper format')
        for kind, data, suffix in [('Theme', theme, ''), ('Builder', builder, '.Builder')]:
            data = data.replace(f'COSMIC {variant.title()}', name)
            fields = dict(ron_fields(data))
            if not {'spacing', 'corner_radii', 'palette', 'accent'} <= fields.keys():
                raise ValueError('Incomplete COSMIC theme')
            live = root / f'{prefix}Theme.{variant.title()}{suffix}/v2'
            saved = Path(f'{bundle}.{kind}/v2')
            for key, value in {'base': data, **fields}.items():
                write(saved / key, value)
                if variant == mode or not (live / key).exists():
                    write(live / key, value)
        for directory in [Path(f'{bundle}.Background/v1'), root / f'{prefix}Background.{variant.title()}/v1']:
            if variant == mode or not (directory / 'all').exists():
                write(directory / 'all', background)
                write(directory / 'same-on-all', 'true\n')
        write(Path(f'{bundle}.Background/v1/base'), background)
    write(root / f'{prefix}Theme.Mode/v1/is_dark', str(mode == 'dark').lower() + '\n')
    write(root / f'{prefix}Theme.Mode/v1/auto_switch', 'false\n')


def apply(config, desktop, mode):
    colors = PALETTES[mode]
    theme = 'Novae' + mode.title()
    state = config / 'novae'
    write(state / 'mode', mode + '\n')
    if desktop != 'plasma':
        merge(config / 'gtk-3.0/settings.ini', 'Settings',
              {'gtk-theme-name': theme, 'gtk-application-prefer-dark-theme': int(mode == 'dark')})
        merge(config / 'gtk-4.0/settings.ini', 'Settings',
              {'gtk-application-prefer-dark-theme': int(mode == 'dark')})
        merge(config / 'qt6ct/qt6ct.conf', 'Appearance',
              {'color_scheme_path': f'/usr/share/novae/qt6ct/{theme}.conf',
               'custom_palette': 'true', 'style': 'Fusion'})
        write(config / 'environment.d/90-novae-qt.conf', 'QT_QPA_PLATFORMTHEME=qt6ct\n')
    if desktop == 'cosmic':
        cosmic(config / 'cosmic', mode)
    if desktop in ('openbox', 'sway'):
        directory = SHARE / 'novae' / 'styles' / desktop
        links = ({'waybar/style.css': 'waybar.css', 'mako/config': 'mako'}
                 if desktop == 'sway' else {'dunst/dunstrc': 'dunstrc'})
        for rel, target in links.items():
            dest = config / rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            if not dest.exists() and not dest.is_symlink():
                dest.symlink_to('../novae/' + target)
        for template in directory.iterdir():
            text = template.read_text().replace('@mode@', mode)
            for key, value in colors.items():
                text = text.replace('@' + key + '@', value)
            write(state / template.name, text)
    if desktop == 'openbox':
        rc = config / 'openbox/rc.xml'
        if rc.exists():
            text = re.sub(r'(<theme>\s*<name>)[^<]+', rf'\g<1>{theme}', rc.read_text(), count=1)
            write(rc, text)


if __name__ == '__main__':
    apply(Path(sys.argv[1]), sys.argv[2], sys.argv[3])

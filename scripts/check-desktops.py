#!/usr/bin/env python3
"""Static integration checks for Novae's downloadable desktop profiles."""
from pathlib import Path
import hashlib
import xml.etree.ElementTree as ET
import yaml


def check(ok, message):
    if not ok:
        raise SystemExit("Desktop validation failed: " + message)

root = Path('.')
chooser_path = root / 'branding/calamares/config/modules/packagechooser.conf'
chooser = yaml.safe_load(chooser_path.read_text())
profiles = {item['id']: item for item in chooser['items']}
expected = {'kde', 'gnome', 'cosmic', 'xfce', 'openbox', 'sway'}
check(set(profiles) == expected, 'all six supported desktop choices must exist')
check(chooser['mode'] == 'required' and chooser['method'] == 'packages',
      'installer must require one desktop and delegate package installs to pacman')
packages_job = yaml.safe_load((root / 'branding/calamares/config/modules/packages.conf').read_text())
check(packages_job.get('backend') == 'pacman' and packages_job.get('update_db') is True
      and packages_job.get('update_system') is True, 'selected desktop packages must install against a synchronized target')
for key, item in profiles.items():
    check(item.get('name') and item.get('description') and item.get('packages'),
          f'incomplete {key} desktop profile')
    check(len(item['packages']) == len(set(item['packages'])), f'duplicate packages in {key}')
    check(item.get('screenshot') == '/usr/share/backgrounds/novae/novae-wallpaper.webp',
          f'{key} profile references an unshipped screenshot')

for key, required in {
    'kde': {'discover', 'plasma-workspace'},
    'xfce': {'xfwm4', 'xfce4-panel', 'xfdesktop'},
    'cosmic': {'cosmic-theme-bundles', 'cosmic-bg'},
    'sway': {'swaybg', 'waybar', 'wofi', 'mako', 'polkit-gnome', 'swaylock'},
    'openbox': {'python-pyxdg', 'xwallpaper', 'dunst', 'tint2', 'polkit-gnome', 'rofi'},
}.items():
    check(required <= set(profiles[key]['packages']), f'incomplete {key} package list')
for path in (root / 'branding/desktop/sessions/openbox/openbox').glob('*.xml'):
    ET.parse(path)
for part in ('sessions', 'styles', 'qt6ct'):
    src = root / 'branding/desktop' / part
    dest = root / 'packages/novae-branding/payload/usr/share/novae' / part
    for path in src.rglob('*'):
        if path.is_file():
            check((dest / path.relative_to(src)).read_bytes() == path.read_bytes(), str(path))
check((root / 'branding/desktop/theme-config.py').read_bytes() ==
      (root / 'packages/novae-branding/payload/usr/lib/novae/theme-config.py').read_bytes(),
      'stale theme generator')
cosmic = set(profiles['cosmic']['packages'])
check({'cosmic-session', 'cosmic-terminal', 'cosmic-text-editor', 'cosmic-store'} <= cosmic,
      'COSMIC package names')
gnome = set(profiles['gnome']['packages'])
check({'gnome-shell', 'gnome-session', 'gnome-control-center', 'gnome-software'} <= gnome,
      'GNOME profile completeness')
check('gdm' not in {p for item in profiles.values() for p in item['packages']},
      'do not install GDM; SDDM is retained')

for theme in ('NovaeDark', 'NovaeLight'):
    base = root / 'branding/desktop' / theme
    for rel in ('index.theme', 'gtk-3.0/gtk.css', 'gtk-4.0/gtk.css', 'gnome-shell/gnome-shell.css',
                'gnome-shell/gnome-shell-theme.gresource.xml', 'openbox-3/themerc'):
        check((base / rel).is_file(), f'missing {theme}/{rel}')
    ET.parse(base / 'gnome-shell/gnome-shell-theme.gresource.xml')
    payload = root / 'packages/novae-branding/payload/usr/share/themes' / theme
    check((payload / 'gtk-3.0/gtk.css').read_bytes() == (base / 'gtk-3.0/gtk.css').read_bytes(),
          f'{theme} GTK theme payload stale; run scripts/sync-branding.sh')
    check((payload / 'gnome-shell/gnome-shell.css').read_bytes() == (base / 'gnome-shell/gnome-shell.css').read_bytes(),
          f'{theme} GNOME Shell payload stale')
    check((payload / 'openbox-3/themerc').read_bytes() == (base / 'openbox-3/themerc').read_bytes(),
          f'{theme} Openbox theme payload stale')

for variant in ('dark', 'light'):
    path = root / f'branding/wallpapers/novae-wallpaper-{variant}.webp'
    check(path.read_bytes()[:4] == b'RIFF', f'missing {variant} WebP wallpaper')
    payload = root / f'packages/novae-branding/payload/usr/share/backgrounds/novae/novae-wallpaper-{variant}.webp'
    check(path.read_bytes() == payload.read_bytes(), f'{variant} wallpaper payload stale')

for script in ('novae-theme', 'novae-desktop-setup'):
    source = root / 'branding/desktop' / script
    check(source.stat().st_mode & 0o111, f'{script} must be executable')
    check((root / 'packages/novae-branding/payload/usr/bin' / script).read_bytes() == source.read_bytes(),
          f'{script} package payload stale')

theme = (root / 'branding/desktop/novae-theme').read_text() + (root / 'branding/desktop/theme-config.py').read_text()
for integration in ('gsettings', 'xfconf-query', 'ThemeBundle.cosmic-', 'neutral_tint', 'swaymsg', 'plasma-apply-colorscheme', 'qt6ct'):
    check(integration in theme, f'missing desktop theme integration: {integration}')
check('plasma-workspace' not in theme and 'KDE Framework' not in theme,
      'theme helper must not require KDE libraries')

setup = (root / 'branding/desktop/novae-desktop-setup').read_text()
check('if [[ $desktop == plasma ]]' in setup and '/usr/share/novae/plasma-defaults' in setup,
      'Plasma defaults must be applied only to Plasma installations')
check(not any((root / 'packages/novae-branding/payload/etc/skel/.config' / name).exists()
               for name in ('kdeglobals', 'plasmarc', 'kwinrc')),
      'non-Plasma users must not inherit KDE-only config')
welcome = (root / 'packages/novae-welcome/welcome.cpp').read_text()
for token in ('gnome-control-center', 'cosmic-settings', 'xfce4-settings-manager', 'lxappearance', 'novae-settings'):
    check(token in welcome, f'Welcome missing desktop integration {token}')
for desktop in ('packages/novae-welcome/novae-welcome-autostart.desktop',
                'branding/plasma-defaults/autostart/novae-first-login.desktop'):
    text = (root / desktop).read_text()
    check('OnlyShowIn=KDE' not in text, f'{desktop} remains KDE-only')

sddm = (root / 'branding/sddm/10-novae.conf').read_text()
check('Current=novae' in sddm and 'sddm.service' in (root / 'branding/calamares/config/modules/services-systemd.conf').read_text(), 'SDDM configuration missing')
print('Six desktop profiles, package downloads, SDDM preservation, GTK/Qt themes, wallpapers and desktop-neutral helpers passed.')

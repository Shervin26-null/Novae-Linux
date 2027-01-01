#!/usr/bin/env python3
"""Exercise nterm user profiles and verify the desktop/installer integration."""
import configparser
import contextlib
import hashlib
import importlib.util
import io
import os
from pathlib import Path
import re
import subprocess
import tempfile
from unittest.mock import patch

import yaml


def check(ok, message):
    if not ok:
        raise SystemExit('nterm validation failed: ' + message)


base = Path('packages/nterm')
meta = (base / '.SRCINFO').read_text()
sources = re.findall(r'\bsource = (\S+)', meta)
sums = re.findall(r'\bsha256sums = ([0-9a-f]{64})', meta)
recipe = (base / 'PKGBUILD').read_text()
check(sources and len(sums) == len(sources) and re.findall(r"'([0-9a-f]{64})'", recipe) == sums,
      'refresh the PKGBUILD and .SRCINFO digests')
check(sources[0].startswith('https://github.com/kovidgoyal/kitty/releases/download/'), 'upstream release URL')
for src, digest in zip(sources[1:], sums[1:]):
    check(hashlib.sha256((base / src).read_bytes()).hexdigest() == digest, src)
for mode in ('Dark', 'Light'):
    palette = (base / f'Novae{mode}.conf').read_text()
    for key in ['foreground', 'background', 'cursor', 'selection_background', 'selection_foreground',
                *(f'color{i}' for i in range(16))]:
        check(re.search(rf'^{key}\s+#[0-9A-Fa-f]{{6}}$', palette, re.M), f'{mode} {key}')
check('include current-theme.conf' in (base / 'nterm.conf').read_text(), 'missing theme include')
entry = configparser.ConfigParser(interpolation=None)
entry.read(base / 'nterm.desktop')
check(entry['Desktop Entry']['Exec'] == 'nterm' and entry['Desktop Entry']['Icon'] == 'nterm', 'launcher')

spec = importlib.util.spec_from_file_location('nterm_config', base / 'nterm_config.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
with tempfile.TemporaryDirectory() as td, patch.dict(os.environ, {}, clear=True), contextlib.redirect_stdout(io.StringIO()):
    root = Path(td)
    os.environ['HOME'] = str(root)
    module.SHARE = root / 'share'
    (module.SHARE / 'themes').mkdir(parents=True)
    (module.SHARE / 'nterm.conf').write_bytes((base / 'nterm.conf').read_bytes())
    for name in ['NovaeDark.conf', 'NovaeLight.conf']:
        (module.SHARE / 'themes' / name).write_bytes((base / name).read_bytes())
    dest = root / '.config/nterm'
    check(module.config_home() == dest, 'default config location')
    module.seed(dest)
    check((dest / 'current-theme.conf').read_bytes() == (base / 'NovaeDark.conf').read_bytes(), 'fresh dark default')
    check(not (root / '.config/kitty').exists(), 'unexpected upstream config writes')
    custom = 'font_size 14\ninclude current-theme.conf\n'
    (dest / 'nterm.conf').write_text(custom)
    for mode in ('light', 'NovaeDark'):
        module.switch(mode)
        expected = 'NovaeLight' if mode == 'light' else mode
        check((dest / 'current-theme.conf').read_bytes() == (base / f'{expected}.conf').read_bytes(), mode)
        check((dest / 'nterm.conf').read_text() == custom, 'personal settings lost')
    xdg = root / 'alternate config'
    os.environ['XDG_CONFIG_HOME'] = str(xdg)
    old = xdg / 'kitty'
    (old / 'sub').mkdir(parents=True)
    (old / 'sub/keys.conf').write_text('map ctrl+x copy_to_clipboard\n')
    (old / 'kitty.conf').write_text(custom + 'include sub/keys.conf\n')
    (old / 'current-theme.conf').write_text('background #abcdef\n')
    (old / 'skip-link').symlink_to(dest / 'nterm.conf')
    new = xdg / 'nterm'
    module.seed(module.config_home())
    check((new / 'nterm.conf').read_bytes() == (old / 'kitty.conf').read_bytes(), 'legacy config migration')
    check((new / 'current-theme.conf').read_bytes() == (old / 'current-theme.conf').read_bytes(), 'legacy palette')
    check((new / 'sub/keys.conf').exists() and not (new / 'skip-link').exists(), 'include or symlink migration')
    module.switch('dark')
    check((old / 'current-theme.conf').read_text() == 'background #abcdef\n', 'legacy palette changed')
    os.environ['NTERM_CONFIG_DIRECTORY'] = str(root / 'isolated')
    module.switch('light')
    check((root / 'isolated/nterm.conf').read_bytes() == (base / 'nterm.conf').read_bytes(), 'profile isolation')
    try:
        module.switch('../../bad')
    except ValueError:
        pass
    else:
        check(False, 'invalid palette accepted')

payload = Path('packages/novae-branding/payload')
for rel, needle in {
    'usr/share/novae/plasma-defaults/kdeglobals': 'TerminalService=nterm.desktop',
    'usr/share/novae/sessions/cosmic/cosmic/com.system76.CosmicSettings.Shortcuts/v1/system_actions': 'Terminal: "nterm"',
    'usr/share/novae/sessions/xfce/xfce4/helpers.rc': 'TerminalEmulator=nterm',
    'usr/share/xfce4/helpers/nterm.desktop': 'X-XFCE-Commands=nterm;',
    'usr/share/glib-2.0/schemas/90_novae.gschema.override': "exec='nterm'",
    'usr/share/novae/sessions/sway/sway/config': 'set $term nterm',
    'usr/share/novae/sessions/openbox/openbox/rc.xml': '<command>nterm</command>',
    'usr/share/novae/sessions/openbox/openbox/menu.xml': '<command>nterm</command>',
    'usr/share/novae/styles/openbox/tint2rc': 'applications/nterm.desktop',
    'etc/skel/.config/fish/config.fish': 'TERMINAL nterm',
    'etc/xdg/xdg-terminals.list': 'nterm.desktop',
    'usr/bin/novae-theme': '/usr/bin/nterm-theme',
}.items():
    check(needle in (payload / rel).read_text(), rel)
check(not (payload / 'etc/skel/.config/kitty').exists(), 'old terminal defaults')
check('nterm' in Path('packages/novae-welcome/welcome.cpp').read_text(), 'Welcome integration')
check('kitty' not in Path('profile/packages.x86_64').read_text().split(), 'stock terminal in live image')
check('nterm' in Path('overlay/usr/local/lib/novae-installer/finish-target').read_text(), 'target checks')
for name in ('nterm', 'build-iso', 'desktop-captures'):
    workflow = yaml.load(Path(f'.github/workflows/{name}.yml').read_text(), Loader=yaml.BaseLoader)
    jobs = workflow['jobs']
    if name != 'nterm':
        check(jobs['nterm']['uses'] == './.github/workflows/nterm.yml', 'missing package workflow')
        job = jobs['build' if name == 'build-iso' else 'capture']
        check(any(step.get('with', {}).get('artifact-ids') == '${{ needs.nterm.outputs.artifact }}'
                  for step in job['steps']), 'missing nterm package download')
    for job in jobs.values():
        for step in job.get('steps', []):
            if 'run' in step:
                subprocess.run(['bash', '-n'], input=step['run'], text=True, check=True)
print('nterm package inputs, six desktops, config migration, theme switching and CI wiring passed.')

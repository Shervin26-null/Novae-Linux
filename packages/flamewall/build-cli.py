#!/usr/bin/env python3
"""Stage the pinned, GPL-3.0-only UFW sources without invoking setup.py as root."""
from pathlib import Path
import re
import sys

source = Path(sys.argv[1])
out = Path(sys.argv[2])
paths = {'#STATE_PREFIX#': '/usr/lib/flamewall', '#CONFIG_PREFIX#': '/etc',
         '#PREFIX#': '/usr', '#SHARE_DIR#': '/usr/share/flamewall',
         '#IPTABLES_DIR#': '/usr/bin', '#VERSION#': '0.36.2'}


def install(src, dest, mode=0o644):
    text = (source / src).read_text()
    for before, after in paths.items():
        text = text.replace(before, after)
    # Retain short ufw-* and ufw6-* netfilter chain IDs, log prefixes and the
    # upstream Python classes. Chain names have kernel-imposed length limits.
    text = text.replace('/ufw', '/flamewall').replace('ufw/', 'flamewall/')
    text = text.replace('ufw-init', 'flamewall-init').replace('ufw.lock', 'flamewall.lock')
    if src.endswith('.py') or src == 'src/ufw':
        text = text.replace('ufw.', 'flamewall.').replace('default/ufw', 'default/flamewall')
        if not src.endswith('backend_iptables.py'):
            text = text.replace('"ufw"', '"flamewall"').replace("'ufw'", "'flamewall'")
        text = text.replace('ufw status', 'flamewall status').replace('ufw %s', 'flamewall %s')
        if src == 'src/ufw':
            text = '#!/usr/bin/python3 -I\n' + text.partition('\n')[2]
            text = text.replace('import flamewall.frontend', '''# Novae Linux changes the CLI and data paths. See /usr/share/licenses/flamewall.
sys.path.insert(0, os.path.join(os.path.dirname(os.path.realpath(__file__)), "../lib/flamewall"))
import flamewall.frontend''')
        # Upstream 0.36.2 predates Python's stricter regex escape warnings.
        text = re.sub(r"(re\.(?:match|split)\()'(?=[^']*\\[ds.])", r"\1r'", text)
        compile(text, dest, 'exec')
    elif src.startswith(('doc/', 'conf/ufw')):
        text = re.sub(r'\bufw\b(?!-(?:user|before|after|log|track|reject|skip))', 'flamewall', text)
        text = text.replace('UFW.8', 'FLAMEWALL.8')
    else:
        text = text.replace('firewall: ufw', 'firewall: flamewall')
    assert not re.search(r'#(?:PREFIX|\w+_PREFIX|\w+_DIR|VERSION)#', text), dest
    path = out / dest
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    path.chmod(mode)


install('src/ufw', 'usr/bin/flamewall', 0o755)
for module in (source / 'src').glob('*.py'):
    install(f'src/{module.name}', f'usr/lib/flamewall/flamewall/{module.name}')
for suffix in ['init', 'init-functions']:
    install(f'src/ufw-{suffix}', f'usr/lib/flamewall/flamewall-{suffix}', 0o755)
for hook in ['before.init', 'after.init']:
    install('src/' + hook, 'etc/flamewall/' + hook, 0o640)
install('conf/ufw.defaults', 'etc/default/flamewall')
install('conf/ufw.conf', 'etc/flamewall/flamewall.conf')
install('conf/sysctl.conf', 'etc/flamewall/sysctl.conf')
for path in (source / 'conf').glob('*.rules'):
    install(f'conf/{path.name}', f'etc/flamewall/{path.name}', 0o640)
    install(f'conf/{path.name}', f'usr/share/flamewall/iptables/{path.name}', 0o640)
for profile in (source / 'profiles').glob('ufw-*'):
    install(f'profiles/{profile.name}', 'etc/flamewall/applications.d/' + profile.name.replace('ufw-', 'flamewall-'))
for suffix in ['.8', '-framework.8']:
    install('doc/ufw' + suffix, 'usr/share/man/man8/flamewall' + suffix)
for file in ['COPYING', 'AUTHORS']:
    dst = out / 'usr/share/licenses/flamewall' / file
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes((source / file).read_bytes())

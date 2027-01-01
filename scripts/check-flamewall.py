#!/usr/bin/env python3
from pathlib import Path
import ast
import hashlib
import re
import xml.etree.ElementTree as ET

path = Path('packages/flamewall')
meta = (path / '.SRCINFO').read_text()
sources = re.findall(r'\tsource = (.+)', meta)
sums = re.findall(r'\tsha256sums = (.+)', meta)
assert len(sources) == len(sums) == 10
assert re.findall(r"'([a-f0-9]{64})'", (path/'PKGBUILD').read_text()) == sums
for name, digest in zip(sources[1:], sums[1:]):
    assert hashlib.sha256((path / name).read_bytes()).hexdigest() == digest, name
for py in path.glob('*.py'):
    ast.parse(py.read_text())
policy = ET.parse(path/'org.novae.flamewall.policy')
assert policy.findtext(".//annotate[@key='org.freedesktop.policykit.exec.path']") == '/usr/lib/flamewall/manage'
assert policy.findtext('.//allow_active') == 'auth_admin'
assert 'flamewall' in Path('profile/packages.x86_64').read_text().splitlines()
assert 'flamewall-manager' in Path('scripts/verify-iso.sh').read_text()
print('Flamewall sources, policy, package metadata and ISO wiring passed.')

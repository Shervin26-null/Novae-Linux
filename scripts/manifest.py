#!/usr/bin/env python3
"""Refresh the source inventory from the staged Git tree, excluding the inventory itself."""
import hashlib
import json
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
def git(*args):
    return subprocess.check_output(['git', *args], cwd=root)

rows = []
for path in sorted(git('ls-files', '-z').decode().split('\0')):
    if not path or path == 'MANIFEST.json':
        continue
    content = git('show', ':' + path)
    rows.append(dict(path=path, size=len(content), sha256=hashlib.sha256(content).hexdigest()))
(root / 'MANIFEST.json').write_text(json.dumps(rows, indent=2) + '\n')
print(f'Indexed {len(rows)} staged files.')

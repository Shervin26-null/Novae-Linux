#!/usr/bin/python3 -I
"""Seed nterm on first launch and switch the terminal palette independently."""
import os
from pathlib import Path
import sys
import tempfile

SHARE = Path('/usr/share/nterm')
THEMES = {'dark': 'NovaeDark', 'light': 'NovaeLight'}


def config_home():
    custom = os.environ.get('NTERM_CONFIG_DIRECTORY')
    if custom:
        return Path(custom).expanduser()
    return Path(os.environ.get('XDG_CONFIG_HOME') or Path.home() / '.config') / 'nterm'


def publish(path, data, *, replace=False):
    """Publish a complete file, even if two terminals launch at the same time."""
    if not replace and os.path.lexists(path):
        return
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        temp = Path(f.name)
        try:
            f.write(data)
            f.close()
            if replace:
                if path.is_symlink():
                    raise ValueError(f'Refusing to overwrite symlink {path}')
                temp.replace(path)
            else:
                try:
                    os.link(temp, path)
                except FileExistsError:
                    pass
        finally:
            temp.unlink(missing_ok=True)


def seed(directory):
    dest = Path(directory)
    dest.mkdir(mode=0o700, parents=True, exist_ok=True)
    main = dest / 'nterm.conf'
    if os.path.lexists(main):
        return
    old = dest.parent / 'kitty'
    # Only migrate a normal user config, never import from a custom profile.
    reuse = (not os.environ.get('NTERM_CONFIG_DIRECTORY') and dest.name == 'nterm'
             and not old.is_symlink() and (old / 'kitty.conf').is_file()
             and not (old / 'kitty.conf').is_symlink())
    if reuse:
        # Keep relative includes working. Skip links, sockets and device files.
        for src in old.rglob('*'):
            if src.is_symlink() or not src.is_file() or src.name in ('kitty.conf', 'nterm.conf'):
                continue
            target = dest / src.relative_to(old)
            if any(parent.is_symlink() for parent in target.parents if parent.is_relative_to(dest)):
                continue
            target.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
            publish(target, src.read_bytes())
    publish(dest / 'current-theme.conf', (SHARE / 'themes/NovaeDark.conf').read_bytes())
    source = old / 'kitty.conf' if reuse else SHARE / 'nterm.conf'
    publish(main, source.read_bytes())


def switch(name):
    theme = THEMES.get(name, name)
    if theme not in THEMES.values():
        raise ValueError('Usage: nterm-theme dark|light')
    dest = config_home()
    seed(dest)
    publish(dest / 'current-theme.conf', (SHARE / 'themes' / (theme + '.conf')).read_bytes(), replace=True)
    print(f'nterm theme set to {theme}. Open a new window or reload with Ctrl+Shift+F5.')


if __name__ == '__main__':
    try:
        switch(sys.argv[1] if len(sys.argv) == 2 else '')
    except (OSError, ValueError) as err:
        sys.exit(str(err))

#!/usr/bin/env python3
"""Insert the live display configuration without rebuilding any boot entries."""
from pathlib import Path
import re
import sys


GRAPHICS = re.compile(
    r'(?m)^[ \t]*if[ \t]+loadfont[ \t]+["\x27]?\$\{prefix\}/fonts/unicode\.pf2'
    r'["\x27]?[ \t]*;[ \t]*then[ \t]*(?:#.*)?$'
)
# Match the entire known title only. Keep unknown variants distinguishable.
TITLES = {
    "Arch Linux install medium": "Start Novae Linux",
    "Arch Linux install medium with speakup screen reader": "Start with screen reader",
    "Run Memtest86+ (RAM test)": "Test memory (Memtest86+)",
    "UEFI Shell": "UEFI shell",
    "UEFI Firmware Settings": "UEFI firmware settings",
    "System shutdown": "Shut down",
    "System restart": "Restart",
}
MENU = re.compile(r'''(?m)^([ \t]*menuentry[ \t]+)(["'])(.*?)\2''')


def rename(match):
    prefix, quote, title = match.groups()
    base = re.sub(r" \((?:%ARCH%|x86_64), [^()]+\)$", "", title)
    return prefix + quote + TITLES.get(base, title) + quote


def patch(text):
    fragment = (Path(__file__).resolve().parents[1] / "branding/grub/grub.cfg").read_text()
    if fragment.strip() not in text:
        start = GRAPHICS.search(text)
        if not start:
            raise SystemExit("Expected the Archiso Unicode loadfont block in grub.cfg")
        # Never consume a menu entry while searching for the block's closing fi.
        end = start.end()
        for line in text[start.end():].splitlines(keepends=True):
            if re.match(r"\s*(?:menuentry|submenu|if|else|elif)\b", line):
                raise SystemExit("Unrecognized Archiso graphics block. Inspect grub.cfg before patching.")
            end += len(line)
            if re.fullmatch(r"\s*fi\s*(?:#.*)?", line):
                break
        else:
            raise SystemExit("Unterminated Archiso graphics block")
        text = text[:start.start()] + fragment.rstrip() + "\n" + text[end:]
    text = MENU.sub(rename, text)
    return text.replace("Arch Linux", "Novae Linux").replace("ArchISO", "Novae Live")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: patch-grub.py GRUB_CONFIG")
    path = Path(sys.argv[1])
    path.write_text(patch(path.read_text()))

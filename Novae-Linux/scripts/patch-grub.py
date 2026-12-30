#!/usr/bin/env python3
"""Apply Novae GRUB branding to Archiso configurations."""
import pathlib
import re
import sys

if len(sys.argv) != 2:
    raise SystemExit("Usage: patch-grub.py GRUB_CONFIG")

path = pathlib.Path(sys.argv[1])
text = path.read_text()

theme = '    set theme="/boot/grub/themes/novae/theme.txt"'

if 'themes/novae/theme.txt' not in text:
    pattern = re.compile(
        r'(?ms)^(?P<i>[ \t]*)if[ \t]+loadfont[ \t]+'
        r'["\']?\$\{prefix\}/fonts/unicode\.pf2["\']?[ \t]*;[ \t]*then[ \t]*\n'
        r'(?P<body>.*?)'
        r'^(?P=i)fi[ \t]*$'
    )
    match = pattern.search(text)

    if not match:
        raise SystemExit("Could not locate Archiso GRUB loadfont block")

    indent = match.group("i")
    body = match.group("body")
    lines = [
        line for line in body.splitlines()
        if not line.strip().startswith("terminal_output ")
        and "themes/novae/theme.txt" not in line
    ]

    for required in ("insmod all_video", "insmod gfxterm", "insmod gfxmenu", "insmod png"):
        if not any(line.strip() == required for line in lines):
            lines.append(indent + "    " + required)

    if not any(line.strip().startswith("set gfxmode=") for line in lines):
        lines.append(indent + '    set gfxmode="auto"')

    if not any(line.strip().startswith("terminal_input ") for line in lines):
        lines.append(indent + "    terminal_input console")

    lines.append(indent + "    terminal_output gfxterm")
    lines.append(indent + theme)
    lines.append(indent + "    export theme")

    replacement = (
        indent + 'if loadfont "${prefix}/fonts/unicode.pf2" ; then\n'
        + "\n".join(lines) + "\n" + indent + "fi"
    )
    text = text[:match.start()] + replacement + text[match.end():]

text = text.replace("Arch Linux", "Novae Linux").replace("ArchISO", "Novae Live")
path.write_text(text)

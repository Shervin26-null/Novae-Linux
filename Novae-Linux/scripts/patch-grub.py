#!/usr/bin/env python3
"""Apply the Novae theme to the upstream Archiso GRUB template."""
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()
old = '''# Use graphics-mode output
if loadfont "${prefix}/fonts/unicode.pf2" ; then
    insmod all_video
    set gfxmode="auto"
    terminal_input console
    terminal_output console
fi'''
new = '''# Use Novae's themed graphical menu; entries sit below the artwork's logo.
if loadfont "${prefix}/fonts/unicode.pf2" ; then
    insmod all_video
    insmod gfxterm
    set gfxmode="auto"
    terminal_input console
    terminal_output gfxterm
    set theme="${prefix}/themes/novae/theme.txt"
fi'''
if old not in text:
    raise SystemExit("Could not locate the expected Archiso GRUB graphics block")
text = text.replace(old, new)
text = text.replace("Arch Linux", "Novae Linux").replace("ArchISO", "Novae Live")
path.write_text(text)

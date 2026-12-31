#!/usr/bin/env python3
"""Regenerate the offline numeric match tables from two local upstream data files."""
from pathlib import Path
import re
import sys

if len(sys.argv) != 3:
    raise SystemExit("usage: update-ids.py NVIDIA-README.md 60-openrgb.rules")
readme, rules = (Path(arg).read_text() for arg in sys.argv[1:])
rows = re.findall(r"\|\s*([0-9A-F]{4}(?:\s+[0-9A-F]{4}\s+[0-9A-F]{4})?)\s*\|$",
                  readme.split("## Compatible GPUs")[1], re.M)
nvidia = {":".join(s.lower().split()) for s in rows}
usb = {a.lower()+":"+b.lower() for a,b in re.findall(
    r'ATTRS\{idVendor\}=="([0-9a-fA-F]{4})",\s*ATTRS\{idProduct\}=="([0-9a-fA-F]{4})"', rules)}
if len(nvidia)<100 or len(usb)<300:
    raise SystemExit("Incomplete input data")
out = "// Generated numeric hardware identifiers. See README.md for sources.\n#pragma once\nnamespace novae {\n"
for name, data in (("nvIds",nvidia),("rgbIds",usb)):
    out += 'inline constexpr char '+name+'[] = R"ids(\\n'.replace('\\n','\n') + '\n'.join(sorted(data)) + '\n)ids";\n'
    print(name,len(data))
Path("hardware.hpp").write_text(out + "}\n")

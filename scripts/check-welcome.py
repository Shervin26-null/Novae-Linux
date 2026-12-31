#!/usr/bin/env python3
"""Validate Novae Welcome source, package metadata and distribution integration."""
from collections import defaultdict
import hashlib
from pathlib import Path
import re
import xml.etree.ElementTree as ET


def check(ok, message):
    if not ok:
        raise SystemExit(f"Welcome validation failed: {message}")


base = Path("packages/novae-welcome")
meta = defaultdict(list)
for line in (base / ".SRCINFO").read_text().splitlines():
    if line.strip():
        key, sep, value = line.strip().partition(" = ")
        check(sep and value, f"invalid metadata line {line!r}")
        meta[key].append(value)
check(meta["pkgname"] == ["novae-welcome"], "package name")
check({"qt6-base", "glibc", "gcc-libs", "pacman"} <= set(meta["depends"]), "runtime dependencies")
check(meta["source"] and len(meta["source"]) == len(meta["sha256sums"]), "source count")
for name, digest in zip(meta["source"], meta["sha256sums"]):
    path = base / name
    check(path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == digest,
          f"{path} differs from .SRCINFO; refresh source hashes")
recipe = (base / "PKGBUILD").read_text()
check(re.findall(r"'([0-9a-f]{64})'", recipe) == meta["sha256sums"], "PKGBUILD hashes")
check("-std=c++26" in (base / "Makefile").read_text(), "C++26 mode")
check("--first-run" in (base / "main.cpp").read_text(), "first-run launch mode")
check("pacman" in (base / "welcome.cpp").read_text(), "read-only update check")
check("desktop.hpp" in meta["source"], "desktop integration helper must be packaged")
helper = (base / "desktop.hpp").read_text()
for desktop in ("gnome", "cosmic", "xfce", "openbox", "sway", "plasma"):
    check(f'"{desktop}"' in helper, f"desktop detection missing {desktop}")
check("QStandardPaths::findExecutable" in helper and "launchFirstAvailable" in helper,
      "desktop actions must resolve installed executables without KDE dependencies")
check("desktopKind()" in (base / "welcome.cpp").read_text(), "Welcome must route actions by active desktop")
check("KDE Frameworks" not in helper and "org.kde" not in helper, "desktop helper must not depend on KDE")
check("-Qu" in (base / "welcome.cpp").read_text(), "update check must not install packages")
check("-Syu" not in (base / "welcome.cpp").read_text(), "welcome must not silently upgrade packages")
for path in base.iterdir():
    if path.is_file() and path.suffix in {".cpp", ".hpp", ".desktop", ".svg"}:
        check("cachy" not in path.read_text(errors="ignore").lower(), f"upstream branding leaked into {path}")
root = ET.parse(base / "novae-welcome.svg").getroot()
check(root.tag == "{http://www.w3.org/2000/svg}svg", "SVG namespace")
check(root.attrib.get("viewBox") == "0 0 128 128", "SVG viewBox")
for desktop in ("novae-welcome.desktop", "novae-welcome-autostart.desktop"):
    text = (base / desktop).read_text()
    check("Name=Novae Welcome" in text and "Exec=novae-welcome" in text, f"desktop entry {desktop}")
check("novae-welcome" in Path("profile/packages.x86_64").read_text(), "missing live package")
check("novae-welcome" in Path("scripts/ci-build.sh").read_text(), "missing ISO repository input")
check("novae-welcome" in Path("overlay/usr/local/lib/novae-installer/finish-target").read_text(), "missing installed-system check")
check("/etc/xdg/autostart/novae-welcome.desktop" in Path("overlay/usr/local/lib/novae-installer/finish-target").read_text(), "missing installed autostart file check")
check("novae-welcome" in Path("scripts/check-overlay.py").read_text(), "missing overlay package invariant")
for workflow in (".github/workflows/build-iso.yml", ".github/workflows/devtools.yml"):
    text = Path(workflow).read_text()
    check("scripts/build-welcome.sh" in text, f"{workflow} does not build the package")
print("Novae Welcome source, checksums, desktop entries, SVG, safe update behavior and ISO integration passed.")

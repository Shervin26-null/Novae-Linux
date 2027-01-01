#!/usr/bin/env python3
"""Check package sources and integration without needing a Qt SDK."""
from collections import defaultdict
import hashlib
from pathlib import Path
import re
import subprocess
import xml.etree.ElementTree as ET

import yaml


def check(ok, message):
    if not ok:
        raise SystemExit(f"Drivers validation failed: {message}")


base = Path("packages/novae-drivers")
meta = defaultdict(list)
for line in (base / ".SRCINFO").read_text().splitlines():
    if line.strip():
        k, sep, v = line.strip().partition(" = ")
        check(sep and v, f"invalid metadata line {line!r}")
        meta[k].append(v)
check(meta["pkgname"] == ["novae-drivers"], "package name")
check({"qt6-base", "qt6-svg", "gcc-libs", "pacman", "polkit"} <= set(meta["depends"]), "runtime dependencies")
check(meta["source"] and len(meta["source"]) == len(meta["sha256sums"]), "source count")
for name, digest in zip(meta["source"], meta["sha256sums"]):
    f = base / name
    check(f.is_file() and hashlib.sha256(f.read_bytes()).hexdigest() == digest,
          f"{f} differs from .SRCINFO, refresh the source hashes")
recipe = (base / "PKGBUILD").read_text()
check(re.findall(r"'([0-9a-f]{64})'", recipe) == meta["sha256sums"], "PKGBUILD hashes")
check("-std=c++26" in (base / "Makefile").read_text(), "C++26 mode")
check("desktop.hpp" in meta["source"], "desktop integration helper must be packaged")
helper = (base / "desktop.hpp").read_text()
for desktop in ("gnome", "cosmic", "xfce", "openbox", "sway", "plasma"):
    check(f'"{desktop}"' in helper, f"desktop detection missing {desktop}")
check("QStandardPaths::findExecutable" in helper and "darkPalette" in helper,
      "Qt app desktop/theme integration must be desktop independent")
check("org.kde" not in helper and "KDE Frameworks" not in helper,
      "Qt app integration must not link to KDE services or frameworks")

header = (base / "catalog.hpp").read_text()
ids = re.findall(r'\{"([a-z0-9._+-]+)"\}', header)
check(len(set(ids)) == len(ids) and {"openrgb","brightnessctl","mesa","nvidia-open-dkms","linux-firmware-realtek"} <= set(ids),
      "driver package allowlist")
check(ET.parse(base / "novae-drivers.svg").getroot().get("viewBox") == "0 0 128 128","icon")
check("Exec=novae-drivers" in (base / "novae-drivers.desktop").read_text(),"launcher")
check("novae-drivers" in Path("overlay/usr/local/lib/novae-installer/finish-target").read_text(), "target checks")
policy = ET.parse(base / "org.novae.drivers.policy")
helper = policy.findtext(".//annotate[@key='org.freedesktop.policykit.exec.path']")
check(helper == "/usr/lib/novae-drivers/install" and helper in (base / "plan.hpp").read_text(),
      "polkit executable")
check(policy.findtext(".//allow_active") == "auth_admin" and
      all(policy.findtext(f".//allow_{user}") == "no" for user in ("any", "inactive")),
      "polkit authentication")
check(Path("scripts/build-drivers.sh").stat().st_mode & 0o111, "builder executable")
for path in ("drivers", "build-iso"):
    workflow = yaml.load(Path(f".github/workflows/{path}.yml").read_text(), Loader=yaml.BaseLoader)
    steps = [step for job in workflow["jobs"].values() for step in job.get("steps", [])]
    check(any("archlinux:latest bash ./scripts/build-drivers.sh" in s.get("run", "") for s in steps),
          f"{path} missing package build")
    for step in steps:
        if "run" in step:
            subprocess.run(["bash", "-n"], input=step["run"], text=True, check=True)
check("work/drivers-package" in Path("scripts/ci-build.sh").read_text(), "missing ISO package input")
print(f"Drivers sources, package metadata, authentication and {len(ids)} unique package names passed.")

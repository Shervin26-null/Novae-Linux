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
        raise SystemExit(f"DevTools validation failed: {message}")


base = Path("packages/novae-devtools")
meta = defaultdict(list)
for line in (base / ".SRCINFO").read_text().splitlines():
    if line.strip():
        k, sep, v = line.strip().partition(" = ")
        check(sep and v, f"invalid metadata line {line!r}")
        meta[k].append(v)
check(meta["pkgname"] == ["novae-devtools"], "package name")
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
tools, kits = header.split("inline constexpr Kit kits[]")
ids = re.findall(r'^\s*\{"([a-z0-9][a-z0-9.+_-]*)",', tools, re.M)
check(len(set(ids)) == len(ids) >= 60 and {"gcc", "llvm", "zig", "python", "jdk-openjdk"} <= set(ids),
      "missing or duplicate tools")
for group in re.findall(r'^\s*\{"[^"]+", "([^"]+)"\}', kits, re.M):
    check(set(group.split()) <= set(ids), f"invalid kit {group}")
policy = ET.parse(base / "org.novae.devtools.policy")
helper = policy.findtext(".//annotate[@key='org.freedesktop.policykit.exec.path']")
check(helper == "/usr/lib/novae-devtools/install" and helper in (base / "plan.hpp").read_text(),
      "polkit executable")
check(policy.findtext(".//allow_active") == "auth_admin" and
      all(policy.findtext(f".//allow_{user}") == "no" for user in ("any", "inactive")),
      "polkit authentication")
check(Path("scripts/build-devtools.sh").stat().st_mode & 0o111, "builder executable")
for path in ("devtools", "build-iso"):
    workflow = yaml.load(Path(f".github/workflows/{path}.yml").read_text(), Loader=yaml.BaseLoader)
    steps = [step for job in workflow["jobs"].values() for step in job.get("steps", [])]
    check(any("archlinux:latest bash ./scripts/build-devtools.sh" in s.get("run", "") for s in steps),
          f"{path} missing package build")
    for step in steps:
        if "run" in step:
            subprocess.run(["bash", "-n"], input=step["run"], text=True, check=True)
check("work/devtools-package" in Path("scripts/ci-build.sh").read_text(), "missing ISO package input")
print(f"DevTools sources, package metadata, authentication and {len(ids)} unique package names passed.")

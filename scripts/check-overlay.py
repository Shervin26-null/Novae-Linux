#!/usr/bin/env python3
"""Check the invariants shared by Archiso, Calamares, and KDE before a build."""
from pathlib import Path
import configparser
import re
import struct
import subprocess
import xml.etree.ElementTree as ET
import yaml


def check(ok, reason):
    if not ok:
        raise SystemExit("Overlay validation: " + reason)


def config(path):
    ini = configparser.ConfigParser(interpolation=None)
    with path.open(encoding="utf-8") as f:
        ini.read_file(f)
    return ini


def png_dimensions(path):
    with path.open("rb") as f:
        header = f.read(26)
    check(header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b'IHDR', str(path))
    check(header[25] == 6, f"expected RGBA PNG: {path}")
    return struct.unpack(">II", header[16:24])


def yaml_file(path):
    return yaml.safe_load(path.read_text(encoding="utf-8"))


brand = Path("packages/novae-branding/payload")
installer = Path("overlay/usr/local/lib/novae-installer")
cal = Path("branding/calamares/config")
packaged_cal = Path("packages/novae-calamares/payload/usr/share/novae/calamares/etc")
for p in [cal/"settings.conf", *(cal/"modules").glob("*.conf")]:
    check(p.read_bytes() == (packaged_cal / p.relative_to(cal)).read_bytes(),
          f"{p} and its package differ. Run scripts/sync-branding.sh")
profile = Path("profile/profiledef.sh").read_text()
directory = re.search(r'^install_dir="([^"]+)"$', profile, re.M)[1]
arch = re.search(r'^arch="([^"]+)"$', profile, re.M)[1]
src = f"/run/archiso/bootmnt/{directory}/{arch}/airootfs.sfs"
check('airootfs_image_type="squashfs"' in profile, "unexpected Archiso image type")
check(yaml_file(cal/"modules/unpackfs.conf")["unpack"] ==
      [dict(source=src, sourcefs="squashfs", destination="")],
      f"unpackfs must use only {src}")
check(src in (installer/"launch").read_text(), "installer launcher path mismatch")
build = Path("scripts/ci-build.sh").read_text()
check(not re.search(r"(?m)^\s*(?:pacstrap|mksquashfs)\b", build),
      "a second filesystem build was introduced")
check("stage-profile.sh" in build and "verify-iso.sh" in build, "missing build stage")
for folder in ("profile/airootfs", "overlay"):
    for path in Path(folder).rglob("*"):
        check(path.suffix not in {".sfs", ".squashfs", ".iso"}, f"nested image {path}")
        check(path.name not in {"passwd", "shadow", "20-live-autologin.conf", "99-novae-live"},
              f"login state in immutable source: {path}")

settings = yaml_file(cal/"settings.conf")
jobs, = [phase["exec"] for phase in settings["sequence"] if "exec" in phase]
ordered = ["mount", "unpackfs", "shellprocess", "packages", "shellprocess@desktop-setup", "luksbootkeyfile", "fstab",
           "initcpiocfg", "initcpio", "users", "grubcfg", "bootloader",
           "shellprocess@novae-finish", "umount"]
check([name for name in jobs if name in ordered] == ordered, "unexpected Calamares install order")
check(dict(id="novae-finish", module="shellprocess", config="novae-finish.conf")
      in settings["instances"], "missing final shellprocess instance")
check(dict(id="desktop-setup", module="shellprocess", config="desktop-setup.conf")
      in settings["instances"], "missing desktop setup shellprocess instance")
check("packagechooser" in [name for phase in settings["sequence"] if "show" in phase for name in phase["show"]],
      "desktop selector is not shown in Calamares")
chooser = yaml_file(cal/"modules/packagechooser.conf")
check(chooser["method"] == "packages" and chooser["mode"] == "required", "desktop chooser must require exactly one package set")
items = {item["id"]: item for item in chooser["items"]}
check(set(items) == {"kde", "gnome", "cosmic", "xfce", "openbox", "sway"}, "desktop chooser options")
for item in items.values():
    check(item.get("packages") and item.get("screenshot"), f"empty desktop profile: {item['id']}")
packages_job = yaml_file(cal/"modules/packages.conf")
check(packages_job["backend"] == "pacman" and packages_job["update_db"] is True
      and packages_job["update_system"] is True,
      "desktop packages must be fetched through a synchronized pacman target")
setup_job = yaml_file(cal/"modules/desktop-setup.conf")
check(setup_job["script"] == ["/usr/bin/novae-desktop-setup"] and setup_job["dontChroot"] is False,
      "desktop setup must run in the target after package installation")
check((brand/"usr/bin/novae-desktop-setup").is_file(), "missing installed desktop selector")
check(not {"plasma-desktop", "plasma-workspace"} & set((installer/"live-packages").read_text().splitlines()),
      "never remove the live Plasma packages unconditionally")
check("plasma_live=" not in (installer/"prepare-target").read_text()
      and packages_job["pacman"]["needed_only"], "Plasma must not be reinstalled unnecessarily")
check("internet" in yaml_file(cal/"modules/welcome.conf")["requirements"]["required"],
      "network must be checked before installation")
for name, script in [("shellprocess", "prepare-target"), ("novae-finish", "finish-target")]:
    job = yaml_file(cal / "modules" / (name + ".conf"))
    check(job["dontChroot"] is False and job["script"] == [f"/usr/local/lib/novae-installer/{script}"],
          f"unsafe or missing chroot command in {name}")
    check("target-guard" in (installer/script).read_text(), "missing chroot guard")
check("autodetect" in yaml_file(cal/"modules/initcpiocfg.conf")["hooks"]["remove"],
      "Calamares must remove autodetect")
check(yaml_file(cal/"modules/initcpio.conf")["kernel"] == "linux-novae", "unexpected kernel")
for script in ("live-user", "launch", "prepare-target", "finish-target"):
    check((installer/script).stat().st_mode & 0o111, f"non-executable {script}")
packages = {line.strip() for line in Path("profile/packages.x86_64").read_text().splitlines()
            if line.strip() and not line.startswith("#")}
removed = set((installer/"live-packages").read_text().splitlines())
check(not {"linux", "linux-headers"} & packages, "stock kernel in live package list")
kept = {"linux-novae", "linux-novae-headers", "linux-novae-firmware", "mkinitcpio", "grub", "efibootmgr", "plymouth",
        "novae-branding", "novae-release", "novae-devtools", "novae-drivers", "novae-welcome", "flamewall", "networkmanager", "sudo", "lsb-release",
        "hicolor-icon-theme", "sddm", "nterm", "xdg-terminal-exec", "fastfetch", "qt6ct"}
check(kept <= packages - removed, f"missing installed packages: {kept - (packages - removed)}")
check({"calamares", "novae-calamares", "mkinitcpio-archiso"} <= removed <= packages,
      "invalid live-only package list")
plasma = {"plasma-desktop", "plasma-workspace", "plasma-nm", "systemsettings", "kinfocenter", "dolphin", "ark", "kate", "sddm-kcm", "polkit-kde-agent", }
check(plasma <= packages, "the KDE live session must remain complete")
check("sddm" in packages and "gdm" not in packages, "SDDM must remain the only display manager")
policy = ET.parse("overlay/usr/share/polkit-1/actions/org.novae.installer.policy")
command = policy.findtext(".//annotate[@key='org.freedesktop.policykit.exec.path']")
check(command == "/usr/local/lib/novae-installer/launch" and
      policy.findtext(".//allow_active") == "auth_self", "invalid installer authentication")
check("'novae:novae' | chpasswd" in (installer/"live-user").read_text(), "live login mismatch")

release = Path("packages/novae-release")
for name in ("os-release", "lsb-release"):
    check("LOGO=novae-linux" in (release/name).read_text().splitlines(), f"bad logo in {name}")
check("DISTRIB_LOGO=novae-linux" in (release/"lsb-release").read_text().splitlines(), "bad LSB logo")
w, h = png_dimensions(Path("branding/logos/novae-linux.png"))
check(w == h and w >= 512, "master must be a high-resolution square")
for size in (16, 22, 24, 32, 48, 64, 96, 128, 192, 256, 512):
    icon = brand/f"usr/share/icons/hicolor/{size}x{size}/apps/novae-linux.png"
    check(png_dimensions(icon) == (size, size), f"wrong dimensions for {icon}")
logo = config(brand/"etc/xdg/kcm-about-distrorc")["General"]["LogoPath"]
check(logo == "/usr/share/icons/hicolor/256x256/apps/novae-linux.png" and
      (brand/logo.lstrip("/")).is_file(), "KDE About logo does not resolve")
check((brand/"usr/share/sddm/themes/novae/logo.png").read_bytes() ==
      (brand/logo.lstrip("/")).read_bytes(), "SDDM logo is stale")
system = Path("overlay/etc/systemd/system")
for unit, command in (("novae-live-user", "/usr/local/lib/novae-installer/live-user"),
                      ("novae-live-keys", "/usr/bin/pacman-key")):
    # The keyring unit runs two ExecStart commands, so retain every line.
    body = (system/(unit + ".service")).read_text()
    check("ConditionPathExists=/run/archiso" in body and "Type=oneshot" in body and
          ("ExecStart=" + command) in body, f"invalid live service: {unit}")
dropin = config(system/"sddm.service.d/20-novae-live.conf")
check(dropin["Unit"]["After"] == dropin["Unit"]["Requires"] == "novae-live-user.service",
      "SDDM must wait for the live user")
check(config(brand/"usr/share/novae/plasma-defaults/kdeglobals")["General"]["ColorScheme"] == "NovaeDark",
      "missing Plasma-only NovaeDark template")
check(not any((brand/"etc/skel/.config"/name).exists() for name in ("kdeglobals", "plasmarc", "kwinrc")),
      "KDE-only defaults must not be copied to every desktop's skeleton")
workflow = yaml.load(Path(".github/workflows/build-iso.yml").read_text(), Loader=yaml.BaseLoader)
check({"kernel", "flamewall", "sessions", "nterm"} <= set(workflow["jobs"]["build"]["needs"]),
      "kernel, nterm, Flamewall and desktop checks must precede the ISO")
firewall_download, = [s["with"] for s in workflow["jobs"]["build"]["steps"]
                      if "download-artifact" in s.get("uses", "")
                      and s["with"].get("path") == "work/flamewall-package"]
check(firewall_download.get("artifact-ids") == "${{ needs.flamewall.outputs.artifact }}"
      and firewall_download.get("merge-multiple") == "true"
      and workflow["jobs"]["flamewall"]["outputs"]["artifact"] == "${{ steps.upload.outputs.artifact-id }}",
      "Flamewall must use the exact verified package from the current workflow")
for standalone in ("drivers", "devtools"):
    app = yaml.load(Path(f".github/workflows/{standalone}.yml").read_text(), Loader=yaml.BaseLoader)
    check("work/kernel-build" not in str(app["jobs"]), f"{standalone} must not modify the kernel cache")
for step in (s for job in workflow["jobs"].values() for s in job.get("steps", [])):
    if "run" in step:
        subprocess.run(["bash", "-n"], input=step["run"], text=True, check=True)
print(f"Shared system {src}, target cleanup, workflow and {w}x{h} logo with 11 icon sizes passed.")

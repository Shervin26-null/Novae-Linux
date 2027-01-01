#!/usr/bin/env python3
"""Source and negative tests. No downloads, compilation, KVM or root privileges."""
import hashlib
import importlib.util
import os
import shutil
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import yaml

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
KERNEL = ROOT / "kernel"
RECIPE = KERNEL / "linux-novae"
SPEC = importlib.util.spec_from_file_location("novae_config", RECIPE / "config.py")
config = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(config)
PACKAGES = {"linux-novae", "linux-novae-headers", "linux-novae-firmware"}
FRAGMENT = config.read(RECIPE / "novae.config")


def run(*cmd, **kwargs):
    return subprocess.run(list(map(str, cmd)), text=True, capture_output=True, **kwargs)


def fields(path, key):
    return [l.strip().split(" = ", 1)[1] for l in path.read_text().splitlines()
            if l.strip().startswith(key + " = ")]


class KernelTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.tmp = Path(directory.name)

    def test_seed_and_rejections(self):
        # This is deliberately a synthetic seed. Only CI can test olddefconfig.
        seed = self.tmp / "seed"
        merged = self.tmp / "config"
        seed.write_text("CONFIG_X86_64=y\nCONFIG_KVM=y\nCONFIG_USB=y\n"
                        "CONFIG_X86_NATIVE_CPU=y\nCONFIG_LOCALVERSION_AUTO=y\n" +
                        "".join(f"CONFIG_FIXTURE_{i}=m\n" for i in range(4100)))
        config.merge(seed, FRAGMENT, 9, merged)
        settings = config.read(merged)
        config.audit(settings, FRAGMENT, 9)
        self.assertEqual(settings["USB"], "y")
        self.assertEqual(settings["FIXTURE_4099"], "m")
        for key in ("BINFMT_MISC", "NAMESPACES", "CGROUPS", "CGROUP_PIDS",
                    "CGROUP_BPF", "PSI", "SECURITY_APPARMOR",
                    "SECURITY_SELINUX", "SECURITY_LANDLOCK", "AUDIT",
                    "NF_TABLES", "NF_NAT", "VETH", "OVERLAY_FS"):
            self.assertIn(settings.get(key), ("y", "m"), key)
        for key in ("KVM", "KVM_INTEL", "KVM_AMD", "VFIO_PCI", "VIRTIO_BLK",
                    "FW_LOADER_COMPRESS_ZSTD", "SQUASHFS_ZSTD", "DM_CRYPT", "OVERLAY_FS",
                    "EROFS_FS", "NFS_FS", "CIFS", "FS_ENCRYPTION", "FS_VERITY"):
            with self.subTest(key=key), self.assertRaisesRegex(SystemExit, "CONFIG_" + key):
                config.audit({**settings, key: "n"}, FRAGMENT, 9)
        with self.assertRaisesRegex(SystemExit, "X86_NATIVE_CPU"):
            config.audit({**settings, "X86_NATIVE_CPU": "y"}, FRAGMENT, 9)
        with self.assertRaisesRegex(SystemExit, "PROTECTED_KVM"):
            config.audit({**settings, "PROTECTED_KVM": "y"}, FRAGMENT, 9)
        with self.assertRaisesRegex(SystemExit, "suffix"):
            config.audit(settings, FRAGMENT, 10)
        seed.write_text("CONFIG_X86_64=y\n")
        with self.assertRaisesRegex(SystemExit, "full distribution"):
            config.merge(seed, FRAGMENT, 1, merged)

    def test_metadata_and_checksums(self):
        meta = RECIPE / ".SRCINFO"
        recipe = (RECIPE / "PKGBUILD").read_text()
        fw = KERNEL / "linux-novae-firmware/.SRCINFO"
        self.assertEqual(set(fields(meta, "pkgname") + fields(fw, "pkgname")), PACKAGES)
        version, release = fields(meta, "pkgver")[0], fields(meta, "pkgrel")[0]
        self.assertIn(f"pkgver={version}\n", recipe)
        self.assertIn(f"pkgrel={release}\n", recipe)
        self.assertIn(f"linux-novae={version}-{release}", fields(meta, "depends"))
        sources, sums = fields(meta, "source"), fields(meta, "sha256sums")
        self.assertEqual(len(sources), len(sums))
        self.assertEqual(sources[0], f"https://cdn.kernel.org/pub/linux/kernel/v{version.split('.')[0]}.x/linux-{version}.tar.xz")
        for src, checksum in zip(sources, sums):
            self.assertRegex(checksum, r"^[0-9a-f]{64}$")
            self.assertIn(checksum, recipe)
            if not src.startswith("https://"):
                self.assertEqual(hashlib.sha256((RECIPE / src).read_bytes()).hexdigest(), checksum)
        self.assertNotIn("localmodconfig", recipe)
        self.assertIn("olddefconfig", recipe)
        for name in ("linux-headers", "libelf", "pahole", "bc", "ccache"):
            self.assertIn(name, fields(meta, "makedepends"))
        for dep in fields(meta, "makedepends"):
            self.assertIn(dep, (KERNEL / "build.sh").read_text().split())
        for path in KERNEL.rglob("*.sh"):
            self.assertTrue(os.access(path, os.X_OK), str(path))

    @unittest.skipUnless(shutil.which("make"), "GNU Make is required for compiler resolution")
    def test_compiler_override(self):
        # Reproduce Kbuild's compiler assignments in two levels of GNU Make.
        # This checks build() without downloading a kernel or needing ccache.
        version = fields(RECIPE / ".SRCINFO", "pkgver")[0]
        src = self.tmp / ("linux-" + version)
        src.mkdir()
        (src / "Makefile").write_text(
            "CC = gcc\nHOSTCC = gcc\n"
            "bzImage:\n\t$(MAKE) -f nested.mk probe\n"
            "modules:\n\t@echo '$(origin CC)|$(CC)' > target\n")
        (src / "nested.mk").write_text(
            "HOSTCC = gcc\nprobe:\n\t@echo '$(origin HOSTCC)|$(HOSTCC)' > host\n")
        result = run("bash", "-ec", 'source ./PKGBUILD; srcdir="$1"; build',
                     "test", self.tmp, cwd=RECIPE, env={**os.environ, "SOURCE_DATE_EPOCH": "1"})
        self.assertEqual(result.returncode, 0, result.stderr)
        for name in ("target", "host"):
            self.assertEqual((src / name).read_text().strip(), "command line|/usr/lib/ccache/bin/gcc")

    def test_compiler_cache_workflow(self):
        workflow = yaml.safe_load((ROOT / ".github/workflows/build-iso.yml").read_text())
        steps = workflow["jobs"]["kernel"]["steps"]
        cache, = [s["with"] for s in steps if s.get("uses", "").startswith("actions/cache@")]
        self.assertEqual(set(cache["path"].split()), {"work/kernel-build/", "~/.cache/ccache/"})
        for prefix in cache["restore-keys"].splitlines():
            self.assertTrue(cache["key"].startswith(prefix))
        self.assertIn("github.run_id", cache["key"])
        docker, = [s["run"] for s in steps if "bash ./kernel/build.sh" in s.get("run", "")]
        self.assertIn('CCACHE_DIR=/ccache', docker)
        self.assertIn('$HOME/.cache/ccache:/ccache', docker)
        self.assertNotIn('CCACHE_UMASK=000', docker)
        script = (KERNEL / "make-packages.sh").read_text()
        self.assertLess(script.index("check-ccache.sh"), script.index("makepkg --noconfirm"))
        self.assertIn("ccache --show-stats", script)
        self.assertIn("ccache --zero-stats", script)

    def test_firmware_manifest(self):
        d = KERNEL / "linux-novae-firmware"
        cmd = run("bash", "-ec", 'source ./PKGBUILD; pkgdir=$1; package', "test", self.tmp, cwd=d)
        self.assertEqual(cmd.returncode, 0, cmd.stderr)
        packages = (self.tmp / "usr/share/linux-novae/firmware-packages").read_text().splitlines()
        self.assertEqual(packages, fields(d / ".SRCINFO", "depends"))
        self.assertTrue({"linux-firmware", "intel-ucode", "amd-ucode", "sof-firmware"} <= set(packages))
        self.assertFalse((self.tmp / "usr/lib/firmware").exists())

    def test_menus(self):
        grub, bios = self.tmp / 'grub', self.tmp / 'syslinux'
        grub.mkdir()
        bios.mkdir()
        for d, menu, command in ((grub, "grub.cfg", "linux"), (bios, "archiso_sys-linux.cfg", "LINUX")):
            (d / menu).write_text(
                f" {command} /%INSTALL_DIR%/boot/%ARCH%/vmlinuz-linux %KERNEL_PARAMS%\n"
                " initrd /%INSTALL_DIR%/boot/%ARCH%/initramfs-linux.img\n"
                " append initrd=boot/initramfs-linux.img\n"
                " # keep vmlinuz-linux-lts intact\n")
        args = ("bash", KERNEL / "boot-menus.sh", grub, bios)
        for mode in ("patch", "patch", "check"):
            r = run(*args, mode)
            self.assertEqual(r.returncode, 0, r.stderr)
        for path in self.tmp.rglob("*.cfg"):
            data = path.read_text()
            self.assertEqual(data.count("vmlinuz-linux-novae "), 1)
            self.assertEqual(data.count("initramfs-linux-novae.img"), 2)
            self.assertIn("vmlinuz-linux-lts", data)
        (bios / "other.cfg").write_text("LINUX /vmlinuz-linux\n")
        self.assertNotEqual(run(*args, "check").returncode, 0)

    def test_bundle_rejects_mismatch_and_tampering(self):
        # Stub pacman only for this filename/parser test.
        pacman = self.tmp / "pacman"
        pacman.write_text('#!/bin/sh\ncat "$3"\n')
        pacman.chmod(0o755)
        env = dict(os.environ, PATH=f"{self.tmp}:{os.environ['PATH']}")
        names = [name + ".pkg.tar.zst" for name in sorted(PACKAGES)]
        for name in names:
            (self.tmp / name).write_text(name.split(".")[0] + " 7.4-1\n")
        (self.tmp / "kernel.release").write_text("7.4.0-novae-1\n")
        for name in ["kernel.config", "build-inputs"]:
            (self.tmp / name).write_text("fixture")
        def update():
            (self.tmp / "SHA256SUMS").write_text("".join(
                f"{hashlib.sha256((self.tmp / f).read_bytes()).hexdigest()}  {f}\n"
                for f in ["./" + n for n in names] + ["kernel.release", "kernel.config", "build-inputs"]))
        update()
        args = ("bash", KERNEL / "check-bundle.sh", self.tmp)
        r = run(*args, env=env)
        self.assertEqual(r.returncode, 0, r.stderr)
        (self.tmp / "linux-novae-headers.pkg.tar.zst").write_text("linux-novae-headers 7.3.10-1\n")
        self.assertNotEqual(run(*args, env=env).returncode, 0)
        update()
        self.assertIn("mismatch", run(*args, env=env).stderr)

    def test_wiring(self):
        profile = (ROOT / "profile/packages.x86_64").read_text().splitlines()
        target = ROOT / "overlay/usr/local/lib/novae-installer"
        self.assertTrue(PACKAGES <= set(profile))
        self.assertFalse({"linux", "linux-headers"} & set(profile))
        self.assertFalse(PACKAGES & set((target / "live-packages").read_text().splitlines()))
        self.assertIn("mkinitcpio -p linux-novae", (ROOT / "profile/airootfs/root/customize_airootfs.sh").read_text())
        self.assertIn("== linux-novae ]]", (target / "prepare-target").read_text())
        self.assertIn("linux-novae.preset", (target / "target-guard").read_text())
        self.assertIn("check-kernel", (target / "finish-target").read_text())
        workflow = yaml.load((ROOT / ".github/workflows/build-iso.yml").read_text(), Loader=yaml.BaseLoader)
        jobs = workflow["jobs"]
        upload, = [s for s in jobs["kernel"]["steps"] if "upload-artifact" in s.get("uses", "")]
        download, = [s for s in jobs["build"]["steps"]
                     if "download-artifact" in s.get("uses", "")
                     and s["with"].get("path") == "work/kernel-packages"]
        self.assertEqual(upload["with"]["name"], download["with"]["name"])
        self.assertEqual(upload["with"]["path"].rstrip("/"), download["with"]["path"])
        self.assertIn("kernel/check-bundle.sh", (ROOT / "scripts/ci-build.sh").read_text())


if __name__ == "__main__":
    unittest.main()

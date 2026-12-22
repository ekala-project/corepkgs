"""Install GRUB and generate grub.cfg for ekaos generations.

Usage: grub-builder.py CONFIG-JSON DEFAULT-TOPLEVEL

CONFIG-JSON is written by ekaos/modules/boot/grub.nix. Every generation's
kernel and initrd are copied to <bootDir>/kernels, since the Nix store may
live on a filesystem (or disk) GRUB cannot read. grub-install only runs when
the GRUB package, target devices or EFI settings change, or when
EKAOS_INSTALL_BOOTLOADER / NIXOS_INSTALL_BOOTLOADER is set.
"""

import datetime
import json
import os
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

PROFILES = Path("/nix/var/nix/profiles")


@dataclass
class BootSpec:
    toplevel: Path
    init: str
    kernel: Path
    initrd: Path | None
    kernel_params: list[str]
    label: str
    specialisations: dict[str, "BootSpec"] = field(default_factory=dict)


@dataclass
class Generation:
    profile: str | None
    number: int
    path: Path


def log(msg: str) -> None:
    print(f"grub: {msg}", file=sys.stderr)


def bootspec_from_json(doc: dict[str, Any]) -> BootSpec:
    main = doc["org.nixos.bootspec.v1"]
    specs = doc.get("org.nixos.specialisation.v1", {})
    return BootSpec(
        toplevel=Path(main["toplevel"]),
        init=main["init"],
        kernel=Path(main["kernel"]),
        initrd=Path(main["initrd"]) if main.get("initrd") else None,
        kernel_params=main.get("kernelParams", []),
        label=main.get("label", "ekaos"),
        specialisations={k: bootspec_from_json(v) for k, v in specs.items()},
    )


def read_bootspec(toplevel: Path) -> BootSpec | None:
    path = toplevel / "boot.json"
    try:
        with path.open() as f:
            return bootspec_from_json(json.load(f))
    except (OSError, ValueError, KeyError) as e:
        log(f"skipping {toplevel}: cannot read {path}: {e}")
        return None


def generations(profile: str | None) -> list[Generation]:
    if profile is None:
        directory, prefix = PROFILES, "system"
    else:
        directory, prefix = PROFILES / "system-profiles", profile
    pattern = re.compile(rf"^{re.escape(prefix)}-(\d+)-link$")
    gens = []
    if directory.is_dir():
        for entry in directory.iterdir():
            m = pattern.match(entry.name)
            if m:
                gens.append(Generation(profile, int(m.group(1)), entry))
    return sorted(gens, key=lambda g: g.number)


def profiles() -> list[str]:
    directory = PROFILES / "system-profiles"
    if not directory.is_dir():
        return []
    return sorted(
        p.name
        for p in directory.iterdir()
        if p.is_symlink() and not re.search(r"-\d+-link$", p.name)
    )


class Boot:
    """Copies boot files and maps them to paths GRUB can open."""

    def __init__(self, boot_dir: Path, store_dir: str) -> None:
        self.boot_dir = boot_dir
        self.store_dir = store_dir
        self.kernels = boot_dir / "kernels"
        self.kernels.mkdir(parents=True, exist_ok=True)
        self.used: set[str] = set()
        # GRUB paths are relative to the root of the filesystem holding
        # boot_dir, which may be a separate /boot partition.
        mount = subprocess.run(
            ["findmnt", "-n", "-o", "TARGET", "--target", str(boot_dir)],
            capture_output=True,
            text=True,
        ).stdout.strip()
        rel = boot_dir.resolve().relative_to(Path(mount) if mount else Path("/"))
        self.grub_prefix = "/" + str(rel) if str(rel) != "." else ""

    def root_search(self, grub_probe: str) -> str | None:
        """A `search` command selecting the filesystem holding boot_dir."""
        res = subprocess.run(
            [grub_probe, "--target=fs_uuid", str(self.boot_dir)],
            capture_output=True,
            text=True,
        )
        uuid = res.stdout.strip()
        if res.returncode != 0 or not uuid:
            log(f"could not determine the filesystem UUID of {self.boot_dir}; relying on GRUB's default root")
            return None
        return f"search --no-floppy --fs-uuid --set=root {uuid}"

    def copy(self, path: Path) -> str:
        """Copy a store file to kernels/ and return its GRUB path."""
        real = path.resolve()
        # Path below the store dir, flattened: <hash>-linux-6.12-bzImage
        parts = real.parts
        store_parts = Path(self.store_dir).parts
        if parts[: len(store_parts)] == store_parts:
            parts = parts[len(store_parts):]
        name = "-".join(parts)
        dest = self.kernels / name
        if not dest.exists():
            with tempfile.NamedTemporaryFile(dir=self.kernels, delete=False) as tmp:
                with real.open("rb") as src:
                    while chunk := src.read(1 << 20):
                        tmp.write(chunk)
                tmp.flush()
                os.fsync(tmp.fileno())
            os.rename(tmp.name, dest)
        self.used.add(name)
        return f"{self.grub_prefix}/kernels/{name}"

    def remove_unused(self) -> None:
        for entry in self.kernels.iterdir():
            if entry.name not in self.used:
                entry.unlink()


def grub_quote(s: str) -> str:
    return "'" + s.replace("'", "'\\''") + "'"


def menuentry(boot: Boot, title: str, spec: BootSpec, extra_params: list[str]) -> str:
    kernel = boot.copy(spec.kernel)
    params = " ".join([f"init={spec.init}", *spec.kernel_params, *extra_params])
    lines = [f"menuentry {grub_quote(title)} --class ekaos {{"]
    lines.append(f"  linux {kernel} {params}")
    if spec.initrd is not None:
        lines.append(f"  initrd {boot.copy(spec.initrd)}")
    lines.append("}")
    return "\n".join(lines)


def build_date(path: Path) -> str:
    try:
        ts = path.lstat().st_mtime
    except OSError:
        return "unknown date"
    return datetime.datetime.fromtimestamp(ts).strftime("%Y-%m-%d")


def write_config(cfg: dict[str, Any], boot: Boot, default: Path) -> None:
    default_spec = read_bootspec(default)
    if default_spec is None:
        sys.exit(f"grub: cannot read bootspec of the default configuration {default}")

    distro = cfg["distroName"]
    params = cfg["extraKernelParams"]
    out = [
        "# Generated by ekaos; manual changes are overwritten.",
        f"set timeout={cfg['timeout']}",
        f"set default={grub_quote(cfg['default'])}",
    ]
    search = boot.root_search(f"{cfg['probePackage']}/bin/grub-probe")
    if search:
        out.append(search)
    if cfg["extraConfig"]:
        out.append(cfg["extraConfig"])

    out.append(menuentry(boot, f"{distro} - {default_spec.label}", default_spec, params))
    for name, spec in sorted(default_spec.specialisations.items()):
        out.append(menuentry(boot, f"{distro} - {default_spec.label} ({name})", spec, params))

    if cfg["extraEntries"]:
        out.append(cfg["extraEntries"])

    limit = cfg["configurationLimit"]
    for profile in [None, *profiles()]:
        gens = generations(profile)[-limit:]
        if not gens:
            continue
        title = f"{distro} - " + (f"profile '{profile}'" if profile else "All configurations")
        sub = [f"submenu {grub_quote(title)} {{"]
        for gen in reversed(gens):
            spec = read_bootspec(gen.path)
            if spec is None:
                continue
            desc = f"Generation {gen.number} {spec.label}, built on {build_date(gen.path)}"
            sub.append(menuentry(boot, desc, spec, params))
            for name, sspec in sorted(spec.specialisations.items()):
                sub.append(menuentry(boot, f"{desc} ({name})", sspec, params))
        sub.append("}")
        out.append("\n".join(sub))

    grub_dir = boot.boot_dir / "grub"
    grub_dir.mkdir(parents=True, exist_ok=True)
    target = grub_dir / "grub.cfg"
    tmp = target.with_suffix(".cfg.tmp")
    with tmp.open("w") as f:
        f.write("\n\n".join(out) + "\n")
        f.flush()
        os.fsync(f.fileno())
    os.rename(tmp, target)


def run(cmd: list[str]) -> None:
    log("running " + " ".join(cmd))
    subprocess.run(cmd, check=True)


def install(cfg: dict[str, Any]) -> None:
    boot_dir = cfg["bootDir"]
    state = json.dumps(
        {k: cfg[k] for k in ("package", "efiPackage", "devices", "efiSupport", "efiSysMountPoint",
                             "efiInstallAsRemovable", "canTouchEfiVariables", "bootloaderId")},
        sort_keys=True,
    )
    state_file = Path(boot_dir) / "grub" / "state"
    forced = bool(os.environ.get("EKAOS_INSTALL_BOOTLOADER") or os.environ.get("NIXOS_INSTALL_BOOTLOADER"))
    try:
        unchanged = state_file.read_text() == state
    except OSError:
        unchanged = False
    if unchanged and not forced:
        return

    for device in cfg["devices"]:
        if device == "nodev":
            continue
        run([
            f"{cfg['package']}/bin/grub-install",
            f"--target={cfg['target']}",
            f"--boot-directory={boot_dir}",
            *cfg["extraGrubInstallArgs"],
            device,
        ])

    if cfg["efiSupport"]:
        cmd = [
            f"{cfg['efiPackage']}/bin/grub-install",
            f"--target={cfg['efiTarget']}",
            f"--boot-directory={boot_dir}",
            f"--efi-directory={cfg['efiSysMountPoint']}",
            f"--bootloader-id={cfg['bootloaderId']}",
            *cfg["extraGrubInstallArgs"],
        ]
        if cfg["efiInstallAsRemovable"]:
            cmd.append("--removable")
        if not cfg["canTouchEfiVariables"]:
            cmd.append("--no-nvram")
        run(cmd)

    state_file.parent.mkdir(parents=True, exist_ok=True)
    state_file.write_text(state)


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(f"usage: {sys.argv[0]} CONFIG-JSON DEFAULT-TOPLEVEL")
    with open(sys.argv[1]) as f:
        cfg = json.load(f)
    default = Path(sys.argv[2])

    boot = Boot(Path(cfg["bootDir"]), cfg["storeDir"])
    write_config(cfg, boot, default)
    boot.remove_unused()
    install(cfg)
    os.sync()


if __name__ == "__main__":
    main()

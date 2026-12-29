#!/usr/bin/env python3
"""Create the framegen game profile inside INSTANCE/mc-framegen/profile.

The base instance is never modified. The profile gets its own config/options/
shaderpacks/mods view: shared data (saves, resourcepacks, ...) is symlinked from
the base instance, overrides are copies.
"""
import argparse
import os
import shlex
import shutil
import sys
import time
from pathlib import Path


def symlink(target: Path, link: Path):
    if link.is_symlink() or link.exists():
        if link.is_dir() and not link.is_symlink():
            shutil.rmtree(link)
        else:
            link.unlink()
    os.symlink(str(target), str(link))


def set_property(path: Path, key: str, value: str):
    lines = []
    if path.is_file():
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    else:
        lines = [
            "#This file stores configuration options for Iris",
        ]
    replaced = False
    for i, line in enumerate(lines):
        if line.startswith(key + "="):
            lines[i] = f"{key}={value}"
            replaced = True
    if not replaced:
        lines.append(f"{key}={value}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--wisteria-jar", required=True)
    ap.add_argument("--sundial-zip", required=True)
    ap.add_argument("--fg-config", required=True)
    ap.add_argument("--run-template", required=True)
    ap.add_argument("--sundial-name", default="Sundial_Lite_v1.3.0.zip")
    args = ap.parse_args()

    inst = Path(os.environ["MC_FG_INSTANCE"]).resolve()
    addon = Path(os.environ["MC_FG_ADDON"]).resolve()
    home = Path(os.environ["MC_FG_HOME"]).resolve()
    profile = Path(os.environ["MC_FG_PROFILE"]).resolve()
    wisteria = Path(args.wisteria_jar).resolve()
    sundial = Path(args.sundial_zip).resolve()
    fg_config = Path(args.fg_config).resolve()
    run_template = Path(args.run_template).resolve()

    for p in (wisteria, sundial, fg_config, run_template):
        if not p.is_file():
            raise SystemExit(f"required file missing: {p}")
    if not (inst / "mods").is_dir():
        raise SystemExit(f"instance has no mods directory: {inst / 'mods'}")

    if profile.exists():
        shutil.rmtree(profile)
    profile.mkdir(parents=True)
    (profile / "mods").mkdir()
    (profile / "shaderpacks").mkdir()
    (profile / "logs").mkdir()
    (profile / "crash-reports").mkdir()

    overrides = {
        "config", "options.txt", "logs", "crash-reports", ".mixin.out",
        "shaderpacks", "mods", "mc-framegen",
    }
    # Large/read-mostly game data is shared with the base instance. Small
    # mutable files/dirs (usercache.json, .fabric, figura, ...) are copied so
    # a framegen launch does not write caches into the base instance.
    shared = {
        "saves", "resourcepacks", "data", "defaultconfigs", "downloads",
        "libraries", "versions",
    }
    for entry in sorted(inst.iterdir()):
        if entry.name in overrides:
            continue
        dst = profile / entry.name
        if entry.name in shared:
            symlink(entry, dst)
        elif entry.is_symlink():
            os.symlink(os.readlink(entry), str(dst))
        elif entry.is_dir():
            shutil.copytree(entry, dst, symlinks=True)
        else:
            shutil.copy2(entry, dst)

    skipped = []
    for mod in sorted((inst / "mods").iterdir()):
        if mod.suffix != ".jar":
            continue
        if "figura" in mod.name.lower():
            skipped.append(mod.name)
            continue
        symlink(mod, profile / "mods" / mod.name)
    shutil.copy2(wisteria, profile / "mods" / wisteria.name)

    base_shaders = inst / "shaderpacks"
    if base_shaders.is_dir():
        for sp in sorted(base_shaders.iterdir()):
            symlink(sp, profile / "shaderpacks" / sp.name)
    shutil.copy2(sundial, profile / "shaderpacks" / args.sundial_name)

    base_config = inst / "config"
    if base_config.is_dir():
        shutil.copytree(base_config, profile / "config", symlinks=True)
    else:
        (profile / "config").mkdir()
    sr_dir = profile / "config" / "super_resolution"
    sr_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(fg_config, sr_dir / "config.toml")

    set_property(profile / "config" / "iris.properties", "enableShaders", "true")
    set_property(profile / "config" / "iris.properties", "shaderPack", args.sundial_name)

    base_options = inst / "options.txt"
    op_lines = []
    if base_options.is_file():
        op_lines = base_options.read_text(encoding="utf-8", errors="replace").splitlines()
    replaced = False
    for i, line in enumerate(op_lines):
        if line.startswith("inactivityFpsLimit:"):
            op_lines[i] = 'inactivityFpsLimit:"minimized"'
            replaced = True
    if not replaced:
        op_lines.append('inactivityFpsLimit:"minimized"')
    (profile / "options.txt").write_text("\n".join(op_lines) + "\n", encoding="utf-8")

    env = {
        "MC_FG_INSTANCE": str(inst),
        "MC_FG_ADDON": str(addon),
        "MC_FG_HOME": str(home),
        "MC_FG_PROFILE": str(profile),
        "MC_FG_WIN_JAVA": str(home / "tools" / "win" / "jre" / "bin" / "java.exe"),
        "MC_FG_WINE": str(home / "tools" / "ge-proton" / "GE-Proton11-20-x86_64" / "files" / "bin" / "wine"),
        "MC_FG_WINEPREFIX": str(home / "wineprefix"),
        "MC_FG_SUNDIAL_NAME": args.sundial_name,
    }
    for key in (
        "MC_FG_VERSION", "MC_FG_ASSET_INDEX", "MC_FG_ASSETS", "MC_FG_LINUX_JAVA",
        "MC_FG_CP_WIN", "MC_FG_CP_LINUX", "MC_FG_NATIVES_WIN", "MC_FG_NATIVES_LINUX",
    ):
        if key not in os.environ:
            raise SystemExit(f"missing environment variable {key}; run prepare_game.py first")
        env[key] = os.environ[key]
    (addon / "config.env").write_text(
        "# generated by install.sh; paths of this installation\n"
        + "".join(f"{k}={shlex.quote(v)}\n" for k, v in env.items()),
        encoding="utf-8",
    )

    run_dst = addon / "run.sh"
    shutil.copy2(run_template, run_dst)
    os.chmod(run_dst, 0o755)

    (addon / ".mc-framegen-install").write_text(
        f"mc-framegen addon\nversion=1\ninstance={inst}\nhome={home}\n"
        f"installed={time.strftime('%Y-%m-%d %H:%M:%S')}\n",
        encoding="utf-8",
    )
    (home / ".mc-framegen-home").write_text("mc-framegen runtime home\n", encoding="utf-8")

    print(f"profile created: {profile}")
    print(f"mods linked: {len(list((profile / 'mods').iterdir())) - 1} (+ wisteria)")
    if skipped:
        print("mods skipped in the framegen profile (see README): " + ", ".join(skipped))


if __name__ == "__main__":
    main()

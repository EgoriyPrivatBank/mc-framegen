#!/usr/bin/env python3
"""Prepare Minecraft classpath and natives for the Wine (Windows) and native Linux profiles.

Reads the launcher's shared version JSONs (read-only), reuses jars from the shared
libraries cache, downloads only missing artifacts from the official Mojang/Fabric
maven hosts into the mc-framegen runtime home, and extracts natives for both OSes.
Nothing under the launcher or the base instance is modified.
"""
import argparse
import json
import os
import re
import shlex
import shutil
import sys
import urllib.request
import zipfile
from pathlib import Path

ARCH = "x86_64"

FEATURES = {
    "is_demo_user": False,
    "has_custom_resolution": True,
    "has_quick_plays_support": True,
    "is_quick_play_singleplayer": True,
    "is_quick_play_multiplayer": False,
    "is_quick_play_realms": False,
}


def rule_matches(rule, os_name):
    if "features" in rule:
        for k, v in rule["features"].items():
            if bool(FEATURES.get(k, False)) != bool(v):
                return False
    if "os" in rule:
        o = rule["os"]
        if "name" in o and o["name"] != os_name:
            return False
        if "arch" in o and o["arch"] != ARCH:
            return False
        if "version" in o:
            return False
    return True


def allowed(lib, os_name):
    rules = lib.get("rules")
    if not rules:
        return True
    result = False
    for r in rules:
        if rule_matches(r, os_name):
            result = r.get("action") == "allow"
    return result


def skip_arch_native(name, os_name):
    if os_name == "windows":
        return name.endswith(":natives-windows-arm64") or name.endswith(":natives-windows-x86")
    if os_name == "linux":
        return (
            name.endswith(":natives-linux-arm64")
            or name.endswith(":natives-linux-x86")
            or name.endswith(":linux-aarch_64")
            or name.endswith(":linux-arm32")
        )
    return False


def ensure_jar(rel, url, shared_libs, cache_libs):
    shared = shared_libs / rel
    if shared.is_file():
        return shared
    dest = cache_libs / rel
    if dest.is_file():
        return dest
    if not url:
        raise SystemExit(f"missing download URL for {rel}")
    dest.parent.mkdir(parents=True, exist_ok=True)
    print(f"download {url} -> {dest}", flush=True)
    tmp = dest.with_name(dest.name + ".part")
    with urllib.request.urlopen(url, timeout=120) as r, open(tmp, "wb") as f:
        while True:
            b = r.read(1 << 20)
            if not b:
                break
            f.write(b)
    tmp.replace(dest)
    return dest


def resolve_lib(lib, shared_libs, cache_libs):
    dl = lib.get("downloads", {})
    name = lib["name"]
    art = dl.get("artifact")
    if art:
        rel = art["path"]
        url = art.get("url", "")
    else:
        parts = name.split(":")
        group, artifact, version = parts[0], parts[1], parts[2]
        classifier = parts[3] if len(parts) > 3 else None
        rel = (
            group.replace(".", "/") + "/" + artifact + "/" + version + "/"
            + artifact + "-" + version + (("-" + classifier) if classifier else "") + ".jar"
        )
        base = lib.get("url", "https://maven.fabricmc.net/")
        if not base.endswith("/"):
            base += "/"
        url = base + rel
    return ensure_jar(rel, url, shared_libs, cache_libs)


def extract_natives(natives_jars, natives_dir, ext):
    if natives_dir.exists():
        for old in list(natives_dir.glob("*" + ext)):
            old.unlink()
    natives_dir.mkdir(parents=True, exist_ok=True)
    count = 0
    for j in natives_jars:
        with zipfile.ZipFile(j) as z:
            for n in z.namelist():
                if n.startswith("META-INF/") or n.endswith("/"):
                    continue
                base = os.path.basename(n)
                if ext == ".so":
                    match = base.endswith(".so") or ".so." in base
                else:
                    match = base.lower().endswith(ext)
                if not match:
                    continue
                target = natives_dir / base
                with z.open(n) as src, open(target, "wb") as dst:
                    shutil.copyfileobj(src, dst)
                count += 1
    return count


def find_linux_java(mc_root, override):
    if override:
        p = Path(override)
        if not p.is_file():
            raise SystemExit(f"Linux Java not found: {p}")
        return str(p)
    candidates = []
    jre_root = mc_root / "jre"
    if jre_root.is_dir():
        for d in sorted(jre_root.iterdir()):
            jav = d / "bin" / "java"
            rel = d / "release"
            if jav.is_file() and rel.is_file():
                m = re.search(r'JAVA_VERSION="([^"]+)"', rel.read_text(errors="replace"))
                if m:
                    nums = tuple(int(x) for x in re.findall(r"\d+", m.group(1))[:3])
                    candidates.append((nums, str(jav)))
    for nums, jav in sorted(candidates, reverse=True):
        if nums and nums[0] == 21:
            return jav
    env_java = os.environ.get("JAVA_HOME")
    if env_java and Path(env_java, "bin", "java").is_file():
        return str(Path(env_java, "bin", "java"))
    found = shutil.which("java")
    if found:
        return found
    raise SystemExit(
        "Linux Java 21 not found. Pass --linux-java /path/to/java (the launcher JRE is searched automatically)."
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--instance", required=True)
    ap.add_argument("--mc-root", required=True)
    ap.add_argument("--home", required=True)
    ap.add_argument("--linux-java", default="")
    args = ap.parse_args()

    inst = Path(args.instance).resolve()
    mc_root = Path(args.mc_root).resolve()
    home = Path(args.home).resolve()

    inst_json = inst / "instance.json"
    if not inst_json.is_file():
        raise SystemExit(f"instance.json not found in {inst}")
    data = json.loads(inst_json.read_text())
    runtime = data.get("runtime") or {}
    mc = runtime.get("minecraft") or runtime.get("minecraftVersion")
    loader = runtime.get("fabricLoader")
    if not mc:
        raise SystemExit(f"cannot read Minecraft version from {inst_json}")
    version_id = f"{mc}-fabric{loader}" if loader else mc

    vanilla_json = mc_root / "versions" / mc / f"{mc}.json"
    ver_json = mc_root / "versions" / version_id / f"{version_id}.json"
    client_jar = mc_root / "versions" / mc / f"{mc}.jar"
    for p in (vanilla_json, ver_json, client_jar):
        if not p.is_file():
            raise SystemExit(f"missing required launcher file: {p}")
    vanilla = json.loads(vanilla_json.read_text())
    ver = json.loads(ver_json.read_text())
    asset_index = (vanilla.get("assetIndex") or {}).get("id", "legacy")
    assets_dir = mc_root / "assets"
    if not (assets_dir / "indexes" / f"{asset_index}.json").is_file():
        raise SystemExit(f"asset index missing: {assets_dir}/indexes/{asset_index}.json")

    shared_libs = mc_root / "libraries"
    if not shared_libs.is_dir():
        shared_libs = inst / "libraries"
    if not shared_libs.is_dir():
        raise SystemExit(f"libraries directory not found under {mc_root}")

    all_libs = list(vanilla.get("libraries", [])) + list(ver.get("libraries", []))
    env_lines = {
        "MC_FG_VERSION": version_id,
        "MC_FG_ASSET_INDEX": str(asset_index),
        "MC_FG_ASSETS": str(assets_dir),
    }
    summary = []
    for os_name, ext in (("windows", ".dll"), ("linux", ".so")):
        cache_libs = home / "tools" / f"mc-{os_name}" / "libraries"
        natives_dir = home / "tools" / f"mc-{os_name}" / "natives"
        selected = []
        native_jars = []
        seen = set()
        for lib in all_libs:
            name = lib["name"]
            if name in seen:
                continue
            if not allowed(lib, os_name) or skip_arch_native(name, os_name):
                continue
            seen.add(name)
            jar = resolve_lib(lib, shared_libs, cache_libs)
            selected.append(jar)
            if ":natives-" in name:
                native_jars.append(jar)
        cp = [client_jar] + selected
        if os_name == "windows":
            cp_text = ";".join("Z:" + str(p).replace("/", "\\") for p in cp)
        else:
            cp_text = ":".join(str(p) for p in cp)
        out_dir = home / "tools" / f"mc-{os_name}"
        out_dir.mkdir(parents=True, exist_ok=True)
        cp_file = out_dir / "classpath.txt"
        cp_file.write_text(cp_text)
        (out_dir / "cp-jars.txt").write_text("\n".join(str(p) for p in cp))
        n = extract_natives(native_jars, natives_dir, ext)
        summary.append((os_name, len(cp), len(native_jars), n))
        if os_name == "windows":
            env_lines["MC_FG_CP_WIN"] = str(cp_file)
            env_lines["MC_FG_NATIVES_WIN"] = str(natives_dir)
        else:
            env_lines["MC_FG_CP_LINUX"] = str(cp_file)
            env_lines["MC_FG_NATIVES_LINUX"] = str(natives_dir)

    env_lines["MC_FG_LINUX_JAVA"] = find_linux_java(mc_root, args.linux_java)
    env_file = home / "tools" / "mc_env.sh"
    env_file.parent.mkdir(parents=True, exist_ok=True)
    env_file.write_text(
        "".join(f"export {k}={shlex.quote(v)}\n" for k, v in env_lines.items())
    )
    for os_name, ncp, nnj, nnat in summary:
        print(f"{os_name}: classpath={ncp} jars, native jars={nnj}, extracted natives={nnat}")
    print(f"linux java: {env_lines['MC_FG_LINUX_JAVA']}")
    print(f"env: {env_file}")


if __name__ == "__main__":
    main()

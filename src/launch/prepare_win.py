#!/usr/bin/env python3
"""Build a Windows-side Minecraft classpath/natives tree for the FG Wine profile.

Reads the XMCL shared version JSONs (read-only), selects artifacts for Windows
x86_64, reuses jars already present in the XMCL library cache, downloads only
missing Windows artifacts from the official Mojang library host into the project
downloads directory, and extracts Windows natives. Nothing under ~/.minecraftx
is modified.
"""
import json, os, sys, urllib.request, zipfile, pathlib

HOME = pathlib.Path.home()
XMCL = HOME / ".minecraftx"
PROJECT = HOME / "Projects" / "mc-framegen"
OUT = PROJECT / "downloads" / "mc-win"
LIBS = OUT / "libraries"
NATIVES = OUT / "natives"
SHARED_LIBS = XMCL / "libraries"
VERSIONS = XMCL / "versions"

VANILLA = VERSIONS / "1.21.11" / "1.21.11.json"
FABRIC = VERSIONS / "1.21.11-fabric0.20.1" / "1.21.11-fabric0.20.1.json"
CLIENT_JAR = VERSIONS / "1.21.11" / "1.21.11.jar"

FEATURES = {
    "is_demo_user": False,
    "has_custom_resolution": True,
    "has_quick_plays_support": True,
    "is_quick_play_singleplayer": True,
    "is_quick_play_multiplayer": False,
    "is_quick_play_realms": False,
}

def rule_matches(rule, os_name="windows", os_arch="x86_64"):
    if "features" in rule:
        for k, v in rule["features"].items():
            if bool(FEATURES.get(k, False)) != bool(v):
                return False
    if "os" in rule:
        o = rule["os"]
        if "name" in o and o["name"] != os_name:
            return False
        if "arch" in o:
            # Mojang uses "x86" for 32-bit x86; no arch restriction means any
            if o["arch"] == "x86" and os_arch not in ("x86", "i386", "i686"):
                return False
            if o["arch"] == "arm64" and os_arch != "arm64":
                return False
        if "version" in o:
            return False  # no Windows-version-regex entries expected here
    return True

def allowed(lib):
    rules = lib.get("rules")
    if not rules:
        return True
    result = False
    for r in rules:
        if rule_matches(r):
            result = r.get("action") == "allow"
    return result

def load_libs():
    libs = []
    for path in (VANILLA, FABRIC):
        d = json.load(open(path))
        libs.extend(d.get("libraries", []))
    return libs

def ensure_jar(rel, url):
    shared = SHARED_LIBS / rel
    if shared.is_file():
        return shared
    dest = LIBS / rel
    if dest.is_file():
        return dest
    dest.parent.mkdir(parents=True, exist_ok=True)
    print(f"download {url} -> {dest}")
    tmp = dest.with_suffix(dest.suffix + ".part")
    with urllib.request.urlopen(url) as r, open(tmp, "wb") as f:
        while True:
            b = r.read(1 << 20)
            if not b:
                break
            f.write(b)
    tmp.replace(dest)
    return dest

def main():
    libs = load_libs()
    selected = []
    natives_jars = []
    seen = set()
    for lib in libs:
        if not allowed(lib):
            continue
        dl = lib.get("downloads", {})
        name = lib["name"]
        if name in seen:
            continue
        # Mojang's rules only check the OS name for the Windows native variants;
        # the launcher itself must choose the classifier for its own CPU arch.
        if name.endswith(":natives-windows-arm64") or name.endswith(":natives-windows-x86"):
            continue
        art = dl.get("artifact")
        if art:
            rel = art["path"]
            url = art["url"]
        else:
            # Maven-style entry (Fabric loader/mixin/asm): group:artifact:version[:classifier]
            group, artifact, version, *extra = name.split(":")
            rel = group.replace(".", "/") + "/" + artifact + "/" + version + "/" + artifact + "-" + version + (("-" + extra[0]) if extra else "") + ".jar"
            base = lib.get("url", "https://maven.fabricmc.net/")
            url = base + rel
        seen.add(name)
        jar = ensure_jar(rel, url)
        selected.append(jar)
        if ":natives-windows" in name:
            natives_jars.append(jar)
    cp = [str(CLIENT_JAR)] + [str(p) for p in selected]
    # Also include any Windows native classifiers of Fabric itself? none.
    NATIVES.mkdir(parents=True, exist_ok=True)
    for old in NATIVES.glob("*.dll"):
        old.unlink()
    for j in natives_jars:
        with zipfile.ZipFile(j) as z:
            for n in z.namelist():
                if n.lower().endswith(".dll") and not n.startswith("META-INF/"):
                    target = NATIVES / os.path.basename(n)
                    with z.open(n) as src, open(target, "wb") as dst:
                        dst.write(src.read())
                    print(f"native {j.name}: {os.path.basename(n)}")
    (PROJECT / "tests" / "mc-win").mkdir(parents=True, exist_ok=True)
    (PROJECT / "tests" / "mc-win" / "classpath.txt").write_text(
        ";".join("Z:" + str(p).replace("/", "\\") for p in cp)
    )
    (PROJECT / "tests" / "mc-win" / "cp-jars.txt").write_text("\n".join(str(p) for p in cp))
    print(f"classpath entries: {len(cp)}; native jars: {len(natives_jars)}; natives: {len(list(NATIVES.glob('*.dll')))}")

if __name__ == "__main__":
    main()

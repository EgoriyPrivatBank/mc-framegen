#!/usr/bin/env bash
# Install optional frame generation (ANR FG + SuperResolution + Wisteria) for a
# Minecraft/Fabric instance managed by XMCL, on Linux + NVIDIA, without changing
# the base instance or launcher files. See README.md for details and limits.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=scripts/common.sh
. "$REPO_DIR/scripts/common.sh"

INSTANCE="${MC_FG_INSTANCE:-$HOME/.minecraftx/instances/VR_Sborka_Petryck}"
MC_ROOT="${MC_FG_MC_ROOT:-$HOME/.minecraftx}"
HOME_DIR="${MC_FG_HOME:-$HOME/.local/share/mc-framegen}"
CACHE_DIR=""
WISTERIA_JAR=""
BUILD_WISTERIA=0
LINUX_JAVA=""

ANR_NAME="anr-fg-V.B20-full.zip"
ANR_URL="https://github.com/apex-compute/ANR/releases/download/FG-V.B20/anr-fg-V.B20-full.zip"
ANR_SHA256="999e8b08ac177749880d75018bbe02f6d184730bbd3bb13b68633860bf491598"
JRE_NAME="windows-jre21.zip"
JRE_URL="https://github.com/adoptium/temurin21-binaries/releases/download/jdk-21.0.13.1%2B2/OpenJDK21U-jre_x64_windows_hotspot_21.0.13.1_2.zip"
JRE_SHA256="e15ee1e54a5a3b38027a09cedfa87bc3348d7dd3ce50866dd3d9671d7fffc6c1"
GE_NAME="GE-Proton11-20-x86_64.tar.gz"
GE_URL="https://github.com/GloriousEggroll/proton-ge-custom/releases/download/GE-Proton11-20/GE-Proton11-20-x86_64.tar.gz"
GE_SHA512="8cc9094e25aebf227393b50ebcc4810758f45b39c7361031a063e0c4f91d718b38d1738abbadf52cfd5e0efa50bbaedb349e360b05c4d6ed7f493d5af1a08e0f"
GE_DIR_NAME="GE-Proton11-20-x86_64"
SUNDIAL_NAME="Sundial_Lite_v1.3.0.zip"
SUNDIAL_URL="https://cdn.modrinth.com/data/2cbOUuF5/versions/GCU8kDH0/Sundial%20Lite%20v1.3.0.zip"
SUNDIAL_SHA256="e2d3640fe77b2fff36b3996ddfdde32eda6c2fefe682204189076d131696dac7"
WISTERIA_NAME="wisteria-fabric-1.21.11-0.1.0-alpha.1+1.21.11.jar"
WISTERIA_SHA256="bcbbdaa9c2fcc328031b8c7c5277b183a533c3cf1d75581d3fd7332a329ec660"

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]
  --instance DIR     XMCL instance to extend (default ~/.minecraftx/instances/VR_Sborka_Petryck)
  --home DIR         runtime home for tools/JRE/GE-Proton/wineprefix
                     (default ~/.local/share/mc-framegen)
  --mc-root DIR      XMCL data root with libraries/versions/assets (default ~/.minecraftx)
  --cache-dir DIR    directory with already downloaded archives (anr-fg-V.B20-full.zip,
                     windows-jre21.zip, GE-Proton11-20-x86_64.tar.gz, Sundial_Lite_v1.3.0.zip)
  --wisteria-jar JAR Wisteria jar built from the official GPL source
  --build-wisteria   build Wisteria from source (needs git, JDK 21 and JDK 25)
  --linux-java PATH  Linux Java 21 executable for native fallback launches
  -h, --help         show this help

The base instance is not modified: everything is added under INSTANCE/mc-framegen/.
Frame generation is launched explicitly with INSTANCE/mc-framegen/run.sh; the normal
XMCL launch stays without frame generation. VR launches are automatically native.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --instance) [ $# -ge 2 ] || die "--instance needs a value"; INSTANCE="$2"; shift ;;
    --home) [ $# -ge 2 ] || die "--home needs a value"; HOME_DIR="$2"; shift ;;
    --mc-root) [ $# -ge 2 ] || die "--mc-root needs a value"; MC_ROOT="$2"; shift ;;
    --cache-dir) [ $# -ge 2 ] || die "--cache-dir needs a value"; CACHE_DIR="$2"; shift ;;
    --wisteria-jar) [ $# -ge 2 ] || die "--wisteria-jar needs a value"; WISTERIA_JAR="$2"; shift ;;
    --linux-java) [ $# -ge 2 ] || die "--linux-java needs a value"; LINUX_JAVA="$2"; shift ;;
    --build-wisteria) BUILD_WISTERIA=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
  shift
done

[ "$(uname -s)" = "Linux" ] || die "only Linux x86_64 is supported (host: $(uname -s))"
[ "$(uname -m)" = "x86_64" ] || die "only x86_64 is supported (host: $(uname -m))"
for c in python3 curl unzip tar sha256sum sha512sum; do
  require_cmd "$c"
done

[ -d "$INSTANCE" ] || die "instance directory not found: $INSTANCE"
INSTANCE="$(cd "$INSTANCE" && pwd)"
[ -d "$MC_ROOT" ] || die "launcher data root not found: $MC_ROOT"
MC_ROOT="$(cd "$MC_ROOT" && pwd)"
mkdir -p "$HOME_DIR"
HOME_DIR="$(cd "$HOME_DIR" && pwd)"
if [ -n "$CACHE_DIR" ]; then
  [ -d "$CACHE_DIR" ] || die "cache directory not found: $CACHE_DIR"
  CACHE_DIR="$(cd "$CACHE_DIR" && pwd)"
fi
ADDON="$INSTANCE/mc-framegen"

if [ -e "$ADDON" ] && [ ! -f "$ADDON/.mc-framegen-install" ]; then
  die "$ADDON already exists and has no installer marker; refusing to touch it"
fi

python3 - "$INSTANCE" <<'PY' || exit 1
import json, pathlib, sys
inst = pathlib.Path(sys.argv[1])
data = json.loads((inst / "instance.json").read_text())
rt = data.get("runtime") or {}
mc = rt.get("minecraft"); loader = rt.get("fabricLoader")
if mc != "1.21.11":
    sys.exit(f"unsupported Minecraft version {mc!r} (this build is pinned to 1.21.11)")
if not loader:
    sys.exit("Fabric loader is not configured in instance.json")
mods = [p.name for p in (inst / "mods").glob("*.jar")]
if not any("super_resolution" in n for n in mods):
    sys.exit("SuperResolution mod not found in instance mods/")
if not any("vivecraft" in n for n in mods):
    print("warning: Vivecraft mod not found; VR auto-detection still works by process/flag", file=sys.stderr)
print(f"instance ok: Minecraft {mc}, Fabric {loader}, {len(mods)} mods")
PY

# NVIDIA driver + NGX runtime (unsupported setups stop here with a clear message,
# nothing is changed yet).
if [ ! -f /proc/driver/nvidia/version ]; then
  die "NVIDIA driver not detected (/proc/driver/nvidia/version missing); frame generation is only supported on NVIDIA (tested on GTX 1650). Nothing was changed."
fi
NVNGX_SRC=""
for cand in \
  /usr/lib/nvidia/wine/nvngx.dll \
  /usr/lib64/nvidia/wine/nvngx.dll \
  /usr/lib/x86_64-linux-gnu/nvidia/wine/nvngx.dll; do
  if [ -f "$cand" ]; then NVNGX_SRC="$cand"; break; fi
done
if [ -z "$NVNGX_SRC" ]; then
  NVNGX_SRC="$(find /usr/lib /usr/lib64 -maxdepth 5 -path '*nvidia*wine*nvngx.dll' 2>/dev/null | head -n 1 || true)"
fi
[ -n "$NVNGX_SRC" ] || die "NVIDIA NGX runtime nvngx.dll not found in the installed NVIDIA driver; cannot continue. Nothing was changed."

note "runtime home: $HOME_DIR"
mkdir -p "$HOME_DIR/downloads" "$HOME_DIR/tools"
printf 'mc-framegen runtime home\n' > "$HOME_DIR/.mc-framegen-home"

JRE_ZIP="$(fetch_file "$CACHE_DIR" "$HOME_DIR/downloads" "$JRE_NAME" "$JRE_URL" "sha256:$JRE_SHA256")"
GE_TGZ="$(fetch_file "$CACHE_DIR" "$HOME_DIR/downloads" "$GE_NAME" "$GE_URL" "sha512:$GE_SHA512")"
ANR_ZIP="$(fetch_file "$CACHE_DIR" "$HOME_DIR/downloads" "$ANR_NAME" "$ANR_URL" "sha256:$ANR_SHA256")"
SUNDIAL_ZIP="$(fetch_file "$CACHE_DIR" "$HOME_DIR/downloads" "$SUNDIAL_NAME" "$SUNDIAL_URL" "sha256:$SUNDIAL_SHA256")"

JRE_DIR="$HOME_DIR/tools/win/jre"
if [ ! -f "$JRE_DIR/bin/java.exe" ]; then
  note "extracting Windows Java 21 runtime"
  rm -rf "$HOME_DIR/tools/win" "$HOME_DIR/tools/.jre-tmp"
  mkdir -p "$HOME_DIR/tools/.jre-tmp"
  unzip -q "$JRE_ZIP" -d "$HOME_DIR/tools/.jre-tmp"
  TOP="$(find "$HOME_DIR/tools/.jre-tmp" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  [ -n "$TOP" ] || die "unexpected Windows JRE archive layout"
  mkdir -p "$HOME_DIR/tools/win"
  mv "$TOP" "$JRE_DIR"
  rm -rf "$HOME_DIR/tools/.jre-tmp"
fi
cp -f "$NVNGX_SRC" "$JRE_DIR/bin/nvngx.dll"

GE_DIR="$HOME_DIR/tools/ge-proton/$GE_DIR_NAME"
if [ ! -x "$GE_DIR/files/bin/wine" ]; then
  note "extracting GE-Proton 11-20"
  rm -rf "$HOME_DIR/tools/ge-proton"
  mkdir -p "$HOME_DIR/tools/ge-proton"
  tar -xzf "$GE_TGZ" -C "$HOME_DIR/tools/ge-proton"
fi
WINE="$GE_DIR/files/bin/wine"
[ -x "$WINE" ] || die "GE-Proton Wine not found after extraction: $WINE"

PREFIX="$HOME_DIR/wineprefix"
if [ ! -f "$PREFIX/system.reg" ]; then
  note "creating dedicated Wine prefix (needs a working display)"
  WINEPREFIX="$PREFIX" WINEARCH=win64 WINEDEBUG=-all "$WINE" wineboot -u >/dev/null 2>&1 || true
  # wineboot can return before the prefix is fully written; wait for it.
  for _ in $(seq 1 60); do
    [ -f "$PREFIX/system.reg" ] && break
    sleep 1
  done
fi
[ -f "$PREFIX/system.reg" ] || die "failed to create Wine prefix at $PREFIX; run install from a graphical session"
VKD3D_DIR="$GE_DIR/files/lib/vkd3d/x86_64-windows"
for f in libvkd3d-1.dll libvkd3d-shader-1.dll libvkd3d-utils-1.dll; do
  [ -f "$VKD3D_DIR/$f" ] || die "GE-Proton file missing: $VKD3D_DIR/$f"
  cp -f "$VKD3D_DIR/$f" "$PREFIX/drive_c/windows/system32/$f"
done

note "installing ANR FG / OptiScaler into the addon"
ANR_DIR="$HOME_DIR/tools/anr"
if [ ! -f "$ANR_DIR/game/OptiScaler.ini" ]; then
  rm -rf "$ANR_DIR"
  mkdir -p "$ANR_DIR"
  unzip -q "$ANR_ZIP" -d "$ANR_DIR"
fi
[ -f "$ANR_DIR/game/OptiScaler.ini" ] || die "unexpected ANR archive layout in $ANR_DIR"
mkdir -p "$ADDON"
rm -rf "$ADDON/optiscaler"
cp -a "$ANR_DIR/game/." "$ADDON/optiscaler/"
mv -f "$ADDON/optiscaler/dxgi.dll" "$ADDON/optiscaler/OptiScaler.dll"
python3 - "$ADDON/optiscaler/OptiScaler.ini" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding="utf-8", errors="replace").read()
if re.search(r"(?m)^LogLevel=", s):
    s = re.sub(r"(?m)^LogLevel=.*$", "LogLevel=1", s, count=1)
else:
    s += "\nLogLevel=1\n"
open(p, "w", encoding="utf-8").write(s)
PY
cp -f "$REPO_DIR/agent/fg-agent.jar" "$ADDON/fg-agent.jar"

mkdir -p "$HOME_DIR/tools/sundial"
cp -f "$SUNDIAL_ZIP" "$HOME_DIR/tools/sundial/$SUNDIAL_NAME"

WISTERIA_SOURCE=""
if [ -n "$WISTERIA_JAR" ]; then
  [ -f "$WISTERIA_JAR" ] || die "Wisteria jar not found: $WISTERIA_JAR"
  WISTERIA_SOURCE="$WISTERIA_JAR"
elif [ -n "$CACHE_DIR" ] && [ -f "$CACHE_DIR/$WISTERIA_NAME" ]; then
  WISTERIA_SOURCE="$CACHE_DIR/$WISTERIA_NAME"
elif [ -f "$HOME_DIR/tools/wisteria/$WISTERIA_NAME" ]; then
  WISTERIA_SOURCE="$HOME_DIR/tools/wisteria/$WISTERIA_NAME"
elif [ "$BUILD_WISTERIA" = 1 ]; then
  note "building Wisteria from the official source (this can take several minutes)"
  bash "$REPO_DIR/scripts/build_wisteria.sh" "$HOME_DIR/tools/wisteria" >&2 || die "Wisteria build failed"
  WISTERIA_SOURCE="$HOME_DIR/tools/wisteria/$WISTERIA_NAME"
else
  die "Wisteria jar is not bundled (it contains NVIDIA Streamline binaries). Provide it with --wisteria-jar PATH, --cache-dir DIR containing $WISTERIA_NAME, or build it with --build-wisteria."
fi
[ -f "$WISTERIA_SOURCE" ] || die "Wisteria jar missing: $WISTERIA_SOURCE"
if [ "$(sha256sum "$WISTERIA_SOURCE" | awk '{print $1}')" != "$WISTERIA_SHA256" ]; then
  note "WARNING: supplied Wisteria jar differs from the tested build ($WISTERIA_NAME)"
fi

note "preparing classpath and natives (Windows + Linux)"
PY_ARGS=(--instance "$INSTANCE" --mc-root "$MC_ROOT" --home "$HOME_DIR")
if [ -n "$LINUX_JAVA" ]; then
  PY_ARGS+=(--linux-java "$LINUX_JAVA")
fi
python3 "$REPO_DIR/scripts/prepare_game.py" "${PY_ARGS[@]}" >&2
# shellcheck source=/dev/null
. "$HOME_DIR/tools/mc_env.sh"
export MC_FG_INSTANCE="$INSTANCE"
export MC_FG_ADDON="$ADDON"
export MC_FG_HOME="$HOME_DIR"
export MC_FG_PROFILE="$ADDON/profile"

note "creating the framegen profile (base instance files stay untouched)"
python3 "$REPO_DIR/scripts/install_profile.py" \
  --wisteria-jar "$WISTERIA_SOURCE" \
  --sundial-zip "$HOME_DIR/tools/sundial/$SUNDIAL_NAME" \
  --fg-config "$REPO_DIR/files/configs/super_resolution.fg.toml" \
  --run-template "$REPO_DIR/files/run.sh"

cat <<EOF

Installed.
  Frame generation (default): "$ADDON/run.sh" [--world NAME]
  Frame generation off:       "$ADDON/run.sh" --no-fg
  VR: auto-detected -> native launch without FG; force with --vr
  Logs: $ADDON/profile/logs/ (latest.log, mc-framegen-launch.log,
        mc-framegen-agent.log, mc-framegen/optiscaler/OptiScaler.log,
        .../OptiScaler/custom/Apex Neural Rendering FG/dlssg/nr_fg-*.log)
  XMCL launch is unchanged and runs without frame generation.
  Uninstall: "$REPO_DIR/uninstall.sh" --instance "$INSTANCE" --home "$HOME_DIR"
EOF

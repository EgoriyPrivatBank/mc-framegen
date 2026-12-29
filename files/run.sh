#!/usr/bin/env bash
# mc-framegen launcher for the optional frame-generation profile.
#
# Default: frame generation through ANR FG (OptiScaler + Wisteria/SuperResolution
# in Windows Java under GE-Proton).
# --no-fg / --native : launch the base instance natively with Linux Java, no hooks.
# --vr               : force the native (frame-generation-off) launch.
# VR is also detected automatically (SteamVR processes, flag file, MC_FRAMEGEN_VR=1).
set -euo pipefail

HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
if [ ! -f "$HERE/config.env" ]; then
  echo "mc-framegen: $HERE/config.env not found; run install.sh first" >&2
  exit 1
fi
# shellcheck source=/dev/null
. "$HERE/config.env"

FG=1
VR_FORCE=0
WIN_ONLY=0
WORLD=""
WIDTH=1280
HEIGHT=720
MEM="${MC_FG_DEFAULT_MEM:-8G}"
USERNAME="${MC_FG_USERNAME:-FGTest}"

while [ $# -gt 0 ]; do
  case "$1" in
    --fg) FG=1 ;;
    --no-fg|--native) FG=0 ;;
    --vr) VR_FORCE=1 ;;
    --win) WIN_ONLY=1 ;;
    --world)
      [ $# -ge 2 ] || { echo "mc-framegen: --world needs a value" >&2; exit 2; }
      WORLD="$2"; shift ;;
    --width)
      [ $# -ge 2 ] || { echo "mc-framegen: --width needs a value" >&2; exit 2; }
      WIDTH="$2"; shift ;;
    --height)
      [ $# -ge 2 ] || { echo "mc-framegen: --height needs a value" >&2; exit 2; }
      HEIGHT="$2"; shift ;;
    --mem)
      [ $# -ge 2 ] || { echo "mc-framegen: --mem needs a value" >&2; exit 2; }
      MEM="$2"; shift ;;
    --username)
      [ $# -ge 2 ] || { echo "mc-framegen: --username needs a value" >&2; exit 2; }
      USERNAME="$2"; shift ;;
    --help|-h)
      cat <<'EOF'
Usage: run.sh [options]
  --fg                 force frame generation (default when not in VR)
  --no-fg, --native    launch the base instance natively (no frame generation)
  --vr                 force VR mode: native launch, no frame generation
  --win                launch the framegen profile with Windows Java under
                       Proton but WITHOUT any frame-generation hooks
                       (diagnostics/benchmarks: OpenGL, no OptiScaler/agent)
  --world NAME         quick-play a singleplayer world (default: main menu)
  --width N --height N game window size (default 1280x720)
  --mem SIZE           Java heap (default 8G)
  --username NAME      offline profile name (default FGTest)

VR detection: SteamVR processes (vrserver/vrmonitor/vrdashboard/steamvr),
file mc-framegen-vr.flag in the instance or the framegen profile, or
MC_FRAMEGEN_VR=1. In VR the game always starts natively without any FG hooks.
Offline account only: set MC_FG_USERNAME / MC_FG_UUID / MC_FG_ACCESS_TOKEN
for a real profile. Online servers are not part of the tested configuration.
EOF
      exit 0 ;;
    *)
      echo "mc-framegen: unknown option: $1 (try --help)" >&2
      exit 2 ;;
  esac
  shift
done

LOG_DIR="$MC_FG_PROFILE/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/mc-framegen-launch.log"

log() {
  printf '%s [mc-framegen] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" | tee -a "$LOG_FILE" >&2
}

winpath() {
  local p="$1"
  printf 'Z:%s' "${p//\//\\}"
}

detect_vr() {
  [ "$VR_FORCE" = 1 ] && return 0
  [ "${MC_FRAMEGEN_VR:-0}" = 1 ] && return 0
  [ -f "$MC_FG_INSTANCE/mc-framegen-vr.flag" ] && return 0
  [ -f "$MC_FG_PROFILE/mc-framegen-vr.flag" ] && return 0
  local p
  for p in vrserver vrmonitor vrdashboard steamvr; do
    if pgrep -x "$p" >/dev/null 2>&1; then
      return 0
    fi
  done
  if pgrep -f '[S]teamVR/bin/linux64/vr(server|monitor|dashboard)' >/dev/null 2>&1; then
    return 0
  fi
  return 1
}

make_uuid() {
  python3 - "$1" <<'PY'
import hashlib, sys, uuid
u = bytearray(hashlib.md5(("OfflinePlayer:" + sys.argv[1]).encode()).digest())
u[6] = (u[6] & 0x0f) | 0x30
u[8] = (u[8] & 0x3f) | 0x80
print(uuid.UUID(bytes=bytes(u)))
PY
}

launch_native() {
  local reason="$1"
  if [ ! -x "$MC_FG_LINUX_JAVA" ] && [ ! -f "$MC_FG_LINUX_JAVA" ]; then
    log "ERROR: native Linux Java not found: $MC_FG_LINUX_JAVA"
    exit 1
  fi
  if [ ! -f "$MC_FG_CP_LINUX" ] || [ ! -d "$MC_FG_NATIVES_LINUX" ]; then
    log "ERROR: Linux classpath/natives missing ($MC_FG_CP_LINUX); re-run install.sh"
    exit 1
  fi
  local cp uuid
  cp="$(cat "$MC_FG_CP_LINUX")"
  uuid="${MC_FG_UUID:-$(make_uuid "$USERNAME")}"
  local -a args=(
    "-Xms1G" "-Xmx$MEM" "-XX:+UseG1GC" "-XX:MaxGCPauseMillis=20"
    "-Djava.library.path=$MC_FG_NATIVES_LINUX"
    "-Djna.tmpdir=$MC_FG_NATIVES_LINUX"
    "-Dorg.lwjgl.system.SharedLibraryExtractPath=$MC_FG_NATIVES_LINUX"
    "-Dio.netty.native.workdir=$MC_FG_NATIVES_LINUX"
    "-Dorg.lwjgl.system.stackSize=1024"
    "-Dminecraft.launcher.brand=mc-framegen" "-Dminecraft.launcher.version=1.0"
    "-DFabricMcEmu= net.minecraft.client.main.Main "
    -cp "$cp" net.fabricmc.loader.impl.launch.knot.KnotClient
    --username "$USERNAME" --version "$MC_FG_VERSION" --gameDir "$MC_FG_INSTANCE"
    --assetsDir "$MC_FG_ASSETS" --assetIndex "$MC_FG_ASSET_INDEX"
    --uuid "$uuid" --accessToken "${MC_FG_ACCESS_TOKEN:-0}"
    --clientId 0 --xuid 0 --versionType release
    --width "$WIDTH" --height "$HEIGHT"
  )
  if [ -n "$WORLD" ]; then
    args+=(--quickPlaySingleplayer "$WORLD")
  fi
  log "$reason; launching the base game natively (no frame generation)"
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  [ -n "${WAYLAND_DISPLAY:-}" ] || export WAYLAND_DISPLAY="wayland-1"
  [ -n "${DISPLAY:-}" ] || export DISPLAY=":0"
  cd "$MC_FG_INSTANCE"
  exec "$MC_FG_LINUX_JAVA" "${args[@]}"
}

launch_fg() {
  local -a missing=()
  local jre_dir
  jre_dir="$(dirname "$MC_FG_WIN_JAVA")"

  [ -f /proc/driver/nvidia/version ] || missing+=("NVIDIA driver not detected (/proc/driver/nvidia/version missing)")
  [ -x "$MC_FG_WINE" ] || missing+=("GE-Proton Wine not found: $MC_FG_WINE")
  [ -f "$MC_FG_WIN_JAVA" ] || missing+=("Windows Java not found: $MC_FG_WIN_JAVA")
  [ -f "$jre_dir/nvngx.dll" ] || missing+=("NVIDIA NGX runtime not found in Windows Java: $jre_dir/nvngx.dll")
  [ -f "$MC_FG_ADDON/fg-agent.jar" ] || missing+=("${MC_FG_ADDON}/fg-agent.jar missing")
  [ -f "$MC_FG_ADDON/optiscaler/OptiScaler.dll" ] || missing+=("${MC_FG_ADDON}/optiscaler/OptiScaler.dll missing")
  [ -f "$MC_FG_CP_WIN" ] || missing+=("Windows classpath file missing: $MC_FG_CP_WIN")
  [ -d "$MC_FG_NATIVES_WIN" ] || missing+=("Windows natives directory missing: $MC_FG_NATIVES_WIN")
  [ -d "$MC_FG_WINEPREFIX" ] || missing+=("Wine prefix missing: $MC_FG_WINEPREFIX")
  [ -f "$MC_FG_PROFILE/config/super_resolution/config.toml" ] || missing+=("profile SuperResolution config missing")
  [ -f "$MC_FG_PROFILE/config/iris.properties" ] || missing+=("profile iris.properties missing")
  [ -f "$MC_FG_PROFILE/shaderpacks/${MC_FG_SUNDIAL_NAME:-Sundial_Lite_v1.3.0.zip}" ] || missing+=("SR-compatible shaderpack missing in profile/shaderpacks")

  # With the NVIDIA driver under Wine/Proton + OptiScaler loaded, an OpenGL
  # presentation makes the first swapchain re-create hang. Frame generation
  # therefore only runs with the Vulkan presentation path and an enabled FG mode.
  if ! python3 - "$MC_FG_PROFILE/config/super_resolution/config.toml" <<'PY'
import sys
try:
    import tomllib
except Exception:
    raise SystemExit(0)
with open(sys.argv[1], "rb") as f:
    c = tomllib.load(f)
pres = c.get("presentation", {})
dbg = c.get("debug", {})
fg = c.get("frame_generation", {})
ok = (str(pres.get("backend", "")).upper() == "VULKAN"
      and dbg.get("skip_init_vulkan") is False
      and str(fg.get("mode", "OFF")).upper() not in ("", "OFF"))
raise SystemExit(0 if ok else 1)
PY
  then
    log "FG unavailable: profile SuperResolution config must use presentation.backend=VULKAN, debug.skip_init_vulkan=false and frame_generation.mode!=OFF"
    launch_native "frame generation configuration preflight failed"
  fi

  if [ "${#missing[@]}" -gt 0 ]; then
    local m
    for m in "${missing[@]}"; do
      log "FG unavailable: $m"
    done
    launch_native "frame generation preflight failed"
  fi

  local cp uuid wprofile wagent wdll wnatives
  cp="$(cat "$MC_FG_CP_WIN")"
  uuid="${MC_FG_UUID:-$(make_uuid "$USERNAME")}"
  wprofile="$(winpath "$MC_FG_PROFILE")"
  wagent="$(winpath "$MC_FG_ADDON/fg-agent.jar")"
  wdll="$(winpath "$MC_FG_ADDON/optiscaler/OptiScaler.dll")"
  wnatives="$(winpath "$MC_FG_NATIVES_WIN")"

  local -a args=(
    "-Xms1G" "-Xmx$MEM" "-XX:+UseG1GC" "-XX:MaxGCPauseMillis=20"
    "-Djava.library.path=$wnatives"
    "-Djna.tmpdir=$wnatives"
    "-Dorg.lwjgl.system.SharedLibraryExtractPath=$wnatives"
    "-Dio.netty.native.workdir=$wnatives"
    "-Dorg.lwjgl.system.stackSize=1024"
    "-Dminecraft.launcher.brand=mc-framegen" "-Dminecraft.launcher.version=1.0"
    "-javaagent:$wagent"
    "-Dmc.framegen.optiscaler=$wdll"
    "-Dmc.framegen.gameDir=$wprofile"
    "-DFabricMcEmu= net.minecraft.client.main.Main "
    -cp "$cp" net.fabricmc.loader.impl.launch.knot.KnotClient
    --username "$USERNAME" --version "$MC_FG_VERSION" --gameDir "$wprofile"
    --assetsDir "$(winpath "$MC_FG_ASSETS")" --assetIndex "$MC_FG_ASSET_INDEX"
    --uuid "$uuid" --accessToken "${MC_FG_ACCESS_TOKEN:-0}"
    --clientId 0 --xuid 0 --versionType release
    --width "$WIDTH" --height "$HEIGHT"
  )
  if [ -n "$WORLD" ]; then
    args+=(--quickPlaySingleplayer "$WORLD")
  fi

  log "launching with frame generation: Wine=$MC_FG_WINE, gameDir=$MC_FG_PROFILE, logs=$LOG_DIR"
  export WINEPREFIX="$MC_FG_WINEPREFIX"
  export WINEDEBUG="${MC_FRAMEGEN_WINEDEBUG:--all}"
  unset EGL_PLATFORM || true
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  [ -n "${WAYLAND_DISPLAY:-}" ] || export WAYLAND_DISPLAY="wayland-1"
  [ -n "${DISPLAY:-}" ] || export DISPLAY=":0"
  cd "$MC_FG_PROFILE"
  exec "$MC_FG_WINE" "$(winpath "$MC_FG_WIN_JAVA")" "${args[@]}"
}

launch_windows_plain() {
  local -a missing=()
  [ -x "$MC_FG_WINE" ] || missing+=("GE-Proton Wine not found: $MC_FG_WINE")
  [ -f "$MC_FG_WIN_JAVA" ] || missing+=("Windows Java not found: $MC_FG_WIN_JAVA")
  [ -f "$MC_FG_CP_WIN" ] || missing+=("Windows classpath file missing: $MC_FG_CP_WIN")
  [ -d "$MC_FG_NATIVES_WIN" ] || missing+=("Windows natives directory missing: $MC_FG_NATIVES_WIN")
  [ -d "$MC_FG_WINEPREFIX" ] || missing+=("Wine prefix missing: $MC_FG_WINEPREFIX")
  [ -f "$MC_FG_PROFILE/config/super_resolution/config.toml" ] || missing+=("profile SuperResolution config missing")
  [ -f "$MC_FG_PROFILE/config/iris.properties" ] || missing+=("profile iris.properties missing")
  if [ "${#missing[@]}" -gt 0 ]; then
    local m
    for m in "${missing[@]}"; do
      log "Windows launch unavailable: $m"
    done
    launch_native "Windows launch preflight failed"
  fi

  local cp uuid wprofile wnatives
  cp="$(cat "$MC_FG_CP_WIN")"
  uuid="${MC_FG_UUID:-$(make_uuid "$USERNAME")}"
  wprofile="$(winpath "$MC_FG_PROFILE")"
  wnatives="$(winpath "$MC_FG_NATIVES_WIN")"

  local -a args=(
    "-Xms1G" "-Xmx$MEM" "-XX:+UseG1GC" "-XX:MaxGCPauseMillis=20"
    "-Djava.library.path=$wnatives"
    "-Djna.tmpdir=$wnatives"
    "-Dorg.lwjgl.system.SharedLibraryExtractPath=$wnatives"
    "-Dio.netty.native.workdir=$wnatives"
    "-Dorg.lwjgl.system.stackSize=1024"
    "-Dminecraft.launcher.brand=mc-framegen" "-Dminecraft.launcher.version=1.0"
    "-DFabricMcEmu= net.minecraft.client.main.Main "
    -cp "$cp" net.fabricmc.loader.impl.launch.knot.KnotClient
    --username "$USERNAME" --version "$MC_FG_VERSION" --gameDir "$wprofile"
    --assetsDir "$(winpath "$MC_FG_ASSETS")" --assetIndex "$MC_FG_ASSET_INDEX"
    --uuid "$uuid" --accessToken "${MC_FG_ACCESS_TOKEN:-0}"
    --clientId 0 --xuid 0 --versionType release
    --width "$WIDTH" --height "$HEIGHT"
  )
  if [ -n "$WORLD" ]; then
    args+=(--quickPlaySingleplayer "$WORLD")
  fi

  log "launching Windows Java under Proton WITHOUT frame-generation hooks: Wine=$MC_FG_WINE, gameDir=$MC_FG_PROFILE"
  export WINEPREFIX="$MC_FG_WINEPREFIX"
  export WINEDEBUG="${MC_FRAMEGEN_WINEDEBUG:--all}"
  unset EGL_PLATFORM || true
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  [ -n "${WAYLAND_DISPLAY:-}" ] || export WAYLAND_DISPLAY="wayland-1"
  [ -n "${DISPLAY:-}" ] || export DISPLAY=":0"
  cd "$MC_FG_PROFILE"
  exec "$MC_FG_WINE" "$(winpath "$MC_FG_WIN_JAVA")" "${args[@]}"
}

if [ "$WIN_ONLY" = 1 ]; then
  launch_windows_plain
fi

if [ "$FG" = 1 ] && detect_vr; then
  log "VR detected: frame generation is disabled automatically"
  FG=0
fi

if [ "$FG" = 0 ]; then
  if [ "$VR_FORCE" = 1 ]; then
    launch_native "VR mode requested"
  else
    launch_native "frame generation off"
  fi
fi

launch_fg

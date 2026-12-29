#!/usr/bin/env bash
# Launch the Minecraft instance with Windows Java inside Wine.
# Default: no frame generation. --fg additionally loads the OptiScaler/ANR runtime via the Java agent.
set -euo pipefail

PROJ="${MC_FRAMEGEN_PROJECT:-$HOME/Projects/mc-framegen}"
INST="${MC_FRAMEGEN_INSTANCE:-$HOME/.minecraftx/instances/VR_Sborka_Petryck_FG_test}"
JRE="$PROJ/downloads/windows-jre/jdk-21.0.13.1+2-jre"
NATIVES="$PROJ/downloads/mc-win/natives"
ASSETS="${MC_FRAMEGEN_ASSETS:-$HOME/.minecraftx/assets}"
WINEPREFIX="${MC_FRAMEGEN_WINEPREFIX:-$PROJ/wineprefix}"
WINE_BIN="${MC_FRAMEGEN_WINE:-wine}"

FG=0
WATCHDOG=0
WORLD="${MC_FRAMEGEN_WORLD:-TestWorld}"
WIDTH=1280
HEIGHT=720
MEM="4G"
USERNAME="FGTest"

while [ $# -gt 0 ]; do
  case "$1" in
    --fg) FG=1 ;;
    --watchdog) WATCHDOG=1 ;;
    --no-fg) FG=0 ;;
    --world) WORLD="$2"; shift ;;
    --width) WIDTH="$2"; shift ;;
    --height) HEIGHT="$2"; shift ;;
    --mem) MEM="$2"; shift ;;
    --username) USERNAME="$2"; shift ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
  shift
done

winpath() { local p="$1"; printf 'Z:%s' "${p//\//\\}"; }

export WINEPREFIX
export WINEDEBUG="${MC_FRAMEGEN_WINEDEBUG:--all}"
unset EGL_PLATFORM
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/1000}"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"
export DISPLAY="${DISPLAY:-:0}"

UUID="$(python3 -c 'import hashlib,uuid
u=bytearray(hashlib.md5(("OfflinePlayer:"+__import__("os").environ.get("MC_FG_USER","FGTest")).encode()).digest()); u[6]=(u[6]&0x0f)|0x30; u[8]=(u[8]&0x3f)|0x80; print(uuid.UUID(bytes=bytes(u)))' )"
export MC_FG_USER="$USERNAME"
UUID="$(python3 -c 'import hashlib,uuid,os
u=bytearray(hashlib.md5(("OfflinePlayer:"+os.environ["MC_FG_USER"]).encode()).digest()); u[6]=(u[6]&0x0f)|0x30; u[8]=(u[8]&0x3f)|0x80; print(uuid.UUID(bytes=bytes(u)))')"

CP="$(cat "$PROJ/tests/mc-win/classpath.txt")"

AGENT_ARGS=()
if [ "$FG" = 1 ]; then
  AGENT_ARGS+=(
    "-javaagent:$(winpath "$INST/mc-framegen/fg-agent.jar")"
    "-Dmc.framegen.optiscaler=$(winpath "$INST/mc-framegen/optiscaler/OptiScaler.dll")"
    "-Dmc.framegen.gameDir=$(winpath "$INST")"
  )
elif [ "$WATCHDOG" = 1 ]; then
  AGENT_ARGS+=(
    "-javaagent:$(winpath "$INST/mc-framegen/fg-agent.jar")"
    "-Dmc.framegen.watchdog=true"
    "-Dmc.framegen.gameDir=$(winpath "$INST")"
  )
fi

echo "[run_mc_win] instance=$INST fg=$FG world=$WORLD natives=$NATIVES" >&2
cd "$INST"
exec "$WINE_BIN" "$(winpath "$JRE/bin/java.exe")" \
  "-Xms1G" "-Xmx$MEM" -XX:+UseG1GC -XX:MaxGCPauseMillis=20 \
  "-Djava.library.path=$(winpath "$NATIVES")" \
  "-Djna.tmpdir=$(winpath "$NATIVES")" \
  "-Dorg.lwjgl.system.SharedLibraryExtractPath=$(winpath "$NATIVES")" \
  "-Dio.netty.native.workdir=$(winpath "$NATIVES")" \
  "-Dorg.lwjgl.system.stackSize=1024" \
  "-Dminecraft.launcher.brand=mc-framegen" "-Dminecraft.launcher.version=1.0" \
  "${AGENT_ARGS[@]}" \
  "-DFabricMcEmu= net.minecraft.client.main.Main " \
  -cp "$CP" \
  net.fabricmc.loader.impl.launch.knot.KnotClient \
  --username "$USERNAME" --version 1.21.11-fabric0.20.1 \
  --gameDir "$(winpath "$INST")" \
  --assetsDir "$(winpath "$ASSETS")" --assetIndex 29 \
  --uuid "$UUID" --accessToken 0 --clientId 0 --xuid 0 --versionType release \
  --width "$WIDTH" --height "$HEIGHT" \
  --quickPlaySingleplayer "$WORLD"

#!/usr/bin/env bash
# Run one benchmark case on the measurement copy.
# Usage: run_case.sh LABEL LAUNCH(native|win) SHADER(bsl|sundial|complementary|none)
#                     PRESENTATION(OPENGL|VULKAN) FG(OFF|X2) LOWLAT(none|superresolution:nv_reflex)
#                     REFLEX(OFF|ON) [UPSCALE(true|false)] [STABILIZE(true|false)]
set -euo pipefail
LABEL="$1"; LAUNCH="$2"; SHADER="$3"; PRES="$4"; FG="$5"; LOWLAT="$6"; REFLEX="$7"
UPSCALE="${8:-true}"; STABILIZE="${9:-true}"
PROJ="$HOME/Projects/mc-framegen"
INST="${MC_BENCH_INSTANCE:-$HOME/.minecraftx/instances/VR_Sborka_Petryck_FG_meas}"
ADDON="$INST/mc-framegen"
PROFILE="$ADDON/profile"
. "$ADDON/config.env"
OUT="$PROJ/logs/bench/$LABEL"
mkdir -p "$OUT"
WARM="${BENCH_WARM:-20}"
WINDOW="${BENCH_WINDOW:-20}"
TIMEOUT="${BENCH_TIMEOUT:-300}"
WORLD="${BENCH_WORLD:-TestWorld}"

# Both views get the same shader choice for the case.
cp -f "$PROJ/downloads/Sundial_Lite_v1.3.0.zip" "$INST/shaderpacks/" 2>/dev/null || true
python3 "$PROJ/tests/bench/configure.py" \
  --sr "$INST/config/super_resolution/config.toml" --iris "$INST/config/iris.properties" \
  --shader "$SHADER" --presentation OPENGL --fg OFF --low-latency none --reflex OFF \
  --upscale "$UPSCALE" --stabilize "$STABILIZE" --log-frame-rate true --present-indicator false > "$OUT/config-base.txt"
python3 "$PROJ/tests/bench/configure.py" \
  --sr "$PROFILE/config/super_resolution/config.toml" --iris "$PROFILE/config/iris.properties" \
  --shader "$SHADER" --presentation "$PRES" --fg "$FG" --low-latency "$LOWLAT" --reflex "$REFLEX" \
  --upscale "$UPSCALE" --stabilize "$STABILIZE" --log-frame-rate true --present-indicator false > "$OUT/config-profile.txt"

# Restore the identical world snapshot before every case.
rm -rf "$INST/saves/$WORLD" "$INST/saves/$WORLD.tmp"
cp -a --reflink=auto "$PROJ/build/bench/world-snapshot" "$INST/saves/$WORLD"

if [ "$LAUNCH" = native ]; then
  LOGDIR="$INST/logs"
else
  LOGDIR="$PROFILE/logs"
fi
LOG="$LOGDIR/latest.log"
LOGF="$LOGDIR/bench-$LABEL.log"
[ -f "$LOG" ] && mv -f "$LOG" "$LOGDIR/latest.prev.log" || true
cp -f "$INST/config/super_resolution/config.toml" "$OUT/sr-config-used.toml"
cp -f "$PROFILE/config/super_resolution/config.toml" "$OUT/sr-profile-config-used.toml"
cp -f "$INST/config/iris.properties" "$OUT/base-iris.properties"
cp -f "$PROFILE/config/iris.properties" "$OUT/profile-iris.properties"

# Benchmark determinism: force fullscreen (1920x1080) so Hyprland tiling and
# other windows on the workspace cannot change the game resolution mid-matrix.
for opt in "$INST/options.txt" "$PROFILE/options.txt"; do
  [ -f "$opt" ] || continue
  python3 - "$opt" <<'PY'
import sys
p = sys.argv[1]
lines = open(p).read().splitlines()
out, seen = [], False
for l in lines:
    if l.startswith("fullscreen:"):
        out.append("fullscreen:true"); seen = True
    else:
        out.append(l)
if not seen:
    out.append("fullscreen:true")
open(p, "w").write("\n".join(out) + "\n")
PY
done
if [ -n "${BENCH_MAXFPS:-}" ]; then
  for opt in "$INST/options.txt" "$PROFILE/options.txt"; do
    [ -f "$opt" ] && sed -i "s/^maxFps:.*/maxFps:$BENCH_MAXFPS/" "$opt"
  done
fi
grep -E '^(maxFps|enableVsync|inactivityFpsLimit|renderDistance|simulationDistance|pauseOnLostFocus|fullscreen)' "$INST/options.txt" > "$OUT/base-options.txt"
grep -E '^(maxFps|enableVsync|inactivityFpsLimit|renderDistance|simulationDistance|pauseOnLostFocus|fullscreen)' "$PROFILE/options.txt" > "$OUT/profile-options.txt"

echo "[bench] $LABEL: launch=$LAUNCH shader=$SHADER presentation=$PRES fg=$FG lowlat=$LOWLAT reflex=$REFLEX upscale=$UPSCALE"
if [ "$LAUNCH" = native ]; then
  setsid "$ADDON/run.sh" --no-fg --world "$WORLD" --width 1920 --height 1080 --mem 8G --username FGTest > "$OUT/launch.out" 2>&1 &
elif [ "$FG" = OFF ]; then
  # Windows Java + Proton, no FG: do not load OptiScaler/the agent at all.
  setsid "$ADDON/run.sh" --win --world "$WORLD" --width 1920 --height 1080 --mem 8G --username FGTest > "$OUT/launch.out" 2>&1 &
else
  setsid "$ADDON/run.sh" --world "$WORLD" --width 1920 --height 1080 --mem 8G --username FGTest > "$OUT/launch.out" 2>&1 &
fi
PID=$!
echo "$PID" > "$OUT/pid"
: > "$OUT/gpu.log"
(
  while kill -0 "$PID" 2>/dev/null; do
    ts=$(date +%s.%N)
    vals=$(nvidia-smi --query-gpu=utilization.gpu,memory.used --format=csv,noheader,nounits 2>/dev/null | head -1 | tr -d ' ')
    [ -n "$vals" ] && echo "$ts $vals" >> "$OUT/gpu.log"
    sleep 0.5
  done
) &
GPU_PID=$!

SAMPLE_START=""; SAMPLE_END=""; STATUS="timeout"; LAST_AGE=-1
START=$SECONDS
while kill -0 "$PID" 2>/dev/null; do
  if [ $((SECONDS - START)) -ge "$TIMEOUT" ]; then
    STATUS="timeout"; break
  fi
  if [ -f "$LOG" ]; then
    line=$(grep -a '\[SR frame rate\]' "$LOG" 2>/dev/null | grep -a '| world ' | grep -a '| world ' | tail -1 || true)
    age=$(printf '%s\n' "$line" | sed -nE 's/.*\| world ([0-9]+) s.*/\1/p' || true)
    if [ -n "$age" ]; then
      LAST_AGE="$age"
      if [ -z "$SAMPLE_START" ] && [ "$age" -ge "$WARM" ]; then
        SAMPLE_START=$(date +%s.%N)
        echo "sample_start $SAMPLE_START age $age" >> "$OUT/window.log"
      fi
      if [ -n "$SAMPLE_START" ] && [ "$age" -ge $((WARM + WINDOW)) ]; then
        SAMPLE_END=$(date +%s.%N)
        echo "sample_end $SAMPLE_END age $age" >> "$OUT/window.log"
        STATUS="ok"; break
      fi
    fi
  fi
  sleep 0.5
done

# Focus check at end of the sample
if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  hyprctl activewindow > "$OUT/activewindow.txt" 2>&1 || true
fi

kill -TERM -- "-$PID" 2>/dev/null || true
sleep 2
kill -KILL -- "-$PID" 2>/dev/null || true
if [ "$LAUNCH" = win ]; then
  WINEPREFIX="$MC_FG_WINEPREFIX" "${MC_FG_WINE%/*}/wineserver" -k 2>/dev/null || true
fi
wait "$PID" 2>/dev/null || true
kill "$GPU_PID" 2>/dev/null || true
wait "$GPU_PID" 2>/dev/null || true
[ -f "$LOG" ] && cp -f "$LOG" "$OUT/latest.log"
[ -f "$LOG" ] && cp -f "$LOG" "$LOGF" || true
cp -f "$ADDON/profile/logs/mc-framegen-launch.log" "$OUT/launch-log.txt" 2>/dev/null || true
python3 - "$OUT" "$LABEL" "$LAUNCH" "$SHADER" "$PRES" "$FG" "$LOWLAT" "$REFLEX" "$UPSCALE" "$STABILIZE" "$STATUS" "$SAMPLE_START" "$SAMPLE_END" "$LAST_AGE" <<'PY'
import json, sys
out, *rest = sys.argv[1:]
keys = ["label","launch","shader","presentation","fg","low_latency","reflex","upscale","stabilize","status","sample_start","sample_end","last_age"]
d = dict(zip(keys, rest + [""] * (len(keys) - len(rest))))
json.dump(d, open(out + "/meta.json", "w"), indent=2)
print(json.dumps(d))
PY
echo "[bench] done $LABEL status=$STATUS age=$LAST_AGE"

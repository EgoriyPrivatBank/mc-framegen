#!/usr/bin/env bash
# Run one benchmark case with the game window mapped onto the HEADLESS-1 monitor.
# Usage: run_hidden.sh LABEL LAUNCH SHADER PRES FG LOWLAT REFLEX [UPSCALE] [STABILIZE]
set -euo pipefail
PROJ="$HOME/Projects/mc-framegen"; OUT="$PROJ/logs/bench/$1"
BEFORE=$(hyprctl -j activewindow | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("address",""), d.get("class",""))')
echo "[hidden] before: $BEFORE"
hyprctl eval 'hl.window_rule({ name = "mc-framegen-game", match = { title = "^Minecraft.*" }, workspace = "99 silent", monitor = "HEADLESS-1 silent", no_initial_focus = true, tile = true })' >/dev/null
hyprctl eval 'hl.window_rule({ name = "mc-framegen-game", enabled = true })' >/dev/null
errors=$(hyprctl configerrors | head -3); [ -z "$errors" ] || echo "[hidden] configerrors: $errors"
monitor() {
  while true; do
    ts=$(date +%T)
    aw=$(hyprctl -j activewindow | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("address","-"), d.get("class","-"))' 2>/dev/null || echo err)
    game=$(hyprctl -j clients | python3 -c 'import sys,json
out=[]
for c in json.load(sys.stdin):
    t=c.get("title","")
    if "Minecraft" in t:
        ws=(c.get("workspace") or {}).get("name")
        out.append("title=%r ws=%s mon=%s fs=%s size=%s xwl=%s" % (t, ws, c.get("monitor"), c.get("fullscreen"), c.get("size"), c.get("xwayland")))
print("; ".join(out) or "no-game-window")' 2>/dev/null || echo err)
    echo "$ts active=[$aw] game=[$game]"
    sleep 5
  done
}
mkdir -p "$OUT"
monitor > "$OUT/hidden-check.log" 2>&1 &
MON=$!
cleanup() { kill "$MON" 2>/dev/null || true; hyprctl eval 'hl.window_rule({ name = "mc-framegen-game", enabled = false })' >/dev/null 2>&1 || true; }
trap cleanup EXIT
RCN=0
"$PROJ/tests/bench/run_case.sh" "$@" || RCN=$?
cleanup; trap - EXIT
AFTER=$(hyprctl -j activewindow | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("address",""), d.get("class",""))')
echo "[hidden] after:  $AFTER"
[ "$BEFORE" = "$AFTER" ] && echo "[hidden] active window unchanged" || echo "[hidden] ACTIVE WINDOW CHANGED"
echo "[hidden] window samples:"; sort -u "$OUT/hidden-check.log" | sed -n '1,12p'
exit "$RCN"

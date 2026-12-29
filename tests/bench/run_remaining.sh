#!/usr/bin/env bash
set -u
cd "$HOME/Projects/mc-framegen"
export BENCH_WARM=100 BENCH_WINDOW=15 BENCH_TIMEOUT=360
run() {
  echo "===== $(date +%T) $*"
  bash tests/bench/run_case.sh "$@"
  echo "[matrix] rc=$? for $1"
}
run s4-win-vk-reflex-bsl win bsl VULKAN OFF superresolution:nv_reflex ON true true
run s4-win-vk-reflex-sundial win sundial VULKAN OFF superresolution:nv_reflex ON true true
run s5-win-vk-reflex-fg-sundial win sundial VULKAN X2 superresolution:nv_reflex ON true true
run s2-win-opengl-sundial win sundial OPENGL OFF none OFF true true
run s4-win-vk-reflex-none win none VULKAN OFF superresolution:nv_reflex ON true true
echo "REMAINING_DONE $(date +%T)"

#!/usr/bin/env bash
# Full matrix in fullscreen 1920x1080 (deterministic resolution).
set -u
cd "$HOME/Projects/mc-framegen"
export BENCH_WARM=100 BENCH_WINDOW=15 BENCH_TIMEOUT=360
run() {
  echo "===== $(date +%T) $*"
  bash tests/bench/run_case.sh "$@"
  local rc=$?
  echo "[matrix] rc=$rc for $1"
  return $rc
}
run s1-native-complementary native complementary OPENGL OFF none OFF true true
run s1-native-bsl native bsl OPENGL OFF none OFF true true
run s1-native-sundial native sundial OPENGL OFF none OFF true true
run s1-native-none native none OPENGL OFF none OFF true true
run s2-win-opengl-bsl win bsl OPENGL OFF none OFF true true
run s2-win-opengl-sundial win sundial OPENGL OFF none OFF true true
run s2-win-opengl-none win none OPENGL OFF none OFF true true
run s3-win-vk-bsl win bsl VULKAN OFF none OFF true true
run s3-win-vk-sundial win sundial VULKAN OFF none OFF true true
run s3-win-vk-none win none VULKAN OFF none OFF true true
run s4-win-vk-reflex-bsl win bsl VULKAN OFF superresolution:nv_reflex ON true true
run s4-win-vk-reflex-sundial win sundial VULKAN OFF superresolution:nv_reflex ON true true
run s4-win-vk-reflex-none win none VULKAN OFF superresolution:nv_reflex ON true true
run s5-win-vk-reflex-fg-sundial win sundial VULKAN X2 superresolution:nv_reflex ON true true
echo "MATRIX2_DONE $(date +%T)"

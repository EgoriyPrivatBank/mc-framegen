#!/usr/bin/env bash
set -u
cd "$HOME/Projects/mc-framegen"
export BENCH_WARM="${BENCH_WARM:-100}" BENCH_WINDOW="${BENCH_WINDOW:-15}" BENCH_TIMEOUT="${BENCH_TIMEOUT:-360}"
run() { echo "===== $(date +%T) $*"; tests/bench/run_case.sh "$@" || echo "CASE_FAILED $*"; python3 tests/bench/analyze.py "logs/bench/$1" || true; }
# step 1: native Linux, OpenGL (complementary already measured separately)
run s1-native-bsl    native bsl    OPENGL OFF none OFF true true
run s1-native-sundial native sundial OPENGL OFF none OFF true true
run s1-native-none   native none   OPENGL OFF none OFF true true
# step 2: Windows Java under Proton, OpenGL, no FG
run s2-win-opengl-bsl    win bsl    OPENGL OFF none OFF true true
run s2-win-opengl-sundial win sundial OPENGL OFF none OFF true true
run s2-win-opengl-none   win none   OPENGL OFF none OFF true true
# step 3: + Vulkan presentation
run s3-win-vk-bsl    win bsl    VULKAN OFF none OFF true true
run s3-win-vk-sundial win sundial VULKAN OFF none OFF true true
run s3-win-vk-none   win none   VULKAN OFF none OFF true true
# step 4: + Reflex
run s4-win-vk-reflex-bsl    win bsl    VULKAN OFF superresolution:nv_reflex ON true true
run s4-win-vk-reflex-sundial win sundial VULKAN OFF superresolution:nv_reflex ON true true
run s4-win-vk-reflex-none   win none   VULKAN OFF superresolution:nv_reflex ON true true
# step 5: + FG X2 (needs SR-compatible shaderpack)
run s5-win-vk-reflex-fg-sundial win sundial VULKAN X2 superresolution:nv_reflex ON true true
echo "MATRIX_DONE $(date +%T)"

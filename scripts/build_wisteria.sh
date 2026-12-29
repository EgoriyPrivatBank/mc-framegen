#!/usr/bin/env bash
# Build the Wisteria addon (GPL-3.0-or-later) from the official SuperResolution
# sources. The result bundles NVIDIA Streamline redistributables, so it is built
# locally and is NOT committed to this repository.
#
# Usage: scripts/build_wisteria.sh [output_dir]
# Needs: git, curl, tar, JDK 21 (compile toolchain) and JDK 25 (Gradle runtime).
# Set JDK21_DIR / JDK25_DIR to existing JDK installations to skip downloads.
set -euo pipefail

OUT="${1:-$HOME/.local/share/mc-framegen/tools/wisteria}"
SR_REPO="https://github.com/IReallyWantToSleep/superresolution.git"
SR_COMMIT="99567a9368afdcec838ca2e48784304f8b9cf39d"
MC_CFG="1.21.11"
WISTERIA_JAR="wisteria-fabric-1.21.11-0.1.0-alpha.1+1.21.11.jar"

mkdir -p "$OUT"
WORK="$OUT/src"

if [ ! -d "$WORK/.git" ]; then
  git clone --branch dev "$SR_REPO" "$WORK"
fi
git -C "$WORK" fetch --all --tags --prune
git -C "$WORK" checkout "$SR_COMMIT"
git -C "$WORK" submodule update --init --recursive

fetch_jdk() { # dir url
  local dir="$1" url="$2"
  if [ -x "$dir/bin/java" ]; then
    echo "$dir"
    return
  fi
  mkdir -p "$dir.tmp"
  curl -fL --retry 3 -o "$dir.tar.gz" "$url"
  tar -xzf "$dir.tar.gz" -C "$dir.tmp" --strip-components=1
  mv "$dir.tmp" "$dir"
  rm -f "$dir.tar.gz"
  echo "$dir"
}

JDK21="${JDK21_DIR:-}"
JDK25="${JDK25_DIR:-}"
if [ -z "$JDK21" ]; then
  JDK21="$(fetch_jdk "$OUT/jdk21" "https://github.com/adoptium/temurin21-binaries/releases/download/jdk-21.0.13.1%2B2/OpenJDK21U-jdk_x64_linux_hotspot_21.0.13.1_2.tar.gz")"
fi
if [ -z "$JDK25" ]; then
  JDK25="$(fetch_jdk "$OUT/jdk25" "https://api.adoptium.net/v3/binary/latest/25/ga/linux/x64/jdk/hotspot/normal/eclipse")"
fi

export JAVA_HOME="$JDK25"
export PATH="$JDK25/bin:$PATH"
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-$OUT/.gradle}"

cd "$WORK"
./gradlew :wisteria-fabric:build -Pminecraft_version_config="$MC_CFG" --no-daemon \
  "-Dorg.gradle.java.installations.paths=$JDK21"

JAR="$(find "$WORK/modules/wisteria/fabric/build/libs" -maxdepth 1 -name "$WISTERIA_JAR" | head -n 1)"
if [ -z "$JAR" ]; then
  echo "build finished but $WISTERIA_JAR was not found" >&2
  exit 1
fi
cp -f "$JAR" "$OUT/$WISTERIA_JAR"
echo "built: $OUT/$WISTERIA_JAR"

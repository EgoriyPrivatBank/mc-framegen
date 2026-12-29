#!/usr/bin/env bash
# Remove everything added by install.sh. The base instance and launcher files are
# not touched. By default the runtime home (tools/JRE/GE-Proton/wineprefix) is
# removed too; use --keep-home to keep it for a later reinstall.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=scripts/common.sh
. "$REPO_DIR/scripts/common.sh"

INSTANCE="${MC_FG_INSTANCE:-$HOME/.minecraftx/instances/VR_Sborka_Petryck}"
HOME_DIR="${MC_FG_HOME:-$HOME/.local/share/mc-framegen}"
KEEP_HOME=0

usage() {
  cat <<'EOF'
Usage: ./uninstall.sh [options]
  --instance DIR   XMCL instance that was extended (default as in install.sh)
  --home DIR       runtime home used at install time
  --keep-home      keep tools/JRE/GE-Proton/wineprefix (remove only INSTANCE/mc-framegen)
  -h, --help       show this help

The base instance is not modified. The addon directory is removed only when it
contains the installer marker (.mc-framegen-install).
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --instance) [ $# -ge 2 ] || die "--instance needs a value"; INSTANCE="$2"; shift ;;
    --home) [ $# -ge 2 ] || die "--home needs a value"; HOME_DIR="$2"; shift ;;
    --keep-home) KEEP_HOME=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
  shift
done

if [ -d "$INSTANCE" ]; then
  INSTANCE="$(cd "$INSTANCE" && pwd)"
fi
ADDON="$INSTANCE/mc-framegen"

if [ -e "$ADDON" ] || [ -L "$ADDON" ]; then
  [ -L "$ADDON" ] && die "$ADDON is a symlink; refusing to delete it"
  [ -d "$ADDON" ] || die "$ADDON is not a directory; refusing to delete it"
  [ -f "$ADDON/.mc-framegen-install" ] || die "$ADDON has no installer marker; refusing to delete it"
  rm -rf -- "$ADDON"
  note "removed addon: $ADDON"
else
  note "addon not present: $ADDON"
fi

if [ "$KEEP_HOME" = 1 ]; then
  note "runtime home kept: $HOME_DIR"
  exit 0
fi

if [ -e "$HOME_DIR" ] || [ -L "$HOME_DIR" ]; then
  [ -L "$HOME_DIR" ] && die "$HOME_DIR is a symlink; refusing to delete it"
  [ -d "$HOME_DIR" ] || die "$HOME_DIR is not a directory; refusing to delete it"
  case "$HOME_DIR" in
    "/"|"$HOME") die "refusing to delete unsafe path: $HOME_DIR" ;;
  esac
  [ -f "$HOME_DIR/.mc-framegen-home" ] || die "$HOME_DIR has no .mc-framegen-home marker; refusing to delete it (use --home to point at the installed runtime home)"
  rm -rf -- "$HOME_DIR"
  note "removed runtime home: $HOME_DIR"
else
  note "runtime home not present: $HOME_DIR"
fi

note "uninstall complete; base instance files were not modified"

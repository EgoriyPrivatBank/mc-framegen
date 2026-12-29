#!/usr/bin/env bash
# Shared helpers for install.sh / uninstall.sh.

die() {
  printf '[mc-framegen] ERROR: %s\n' "$*" >&2
  exit 1
}

note() {
  printf '[mc-framegen] %s\n' "$*" >&2
}

have() {
  command -v "$1" >/dev/null 2>&1
}

require_cmd() {
  have "$1" || die "required command not found: $1"
}

verify_sha() {
  local file="$1" want="$2" algo="$3"
  local got
  if [ "$algo" = "sha512" ]; then
    got="$(sha512sum "$file" | awk '{print $1}')"
  else
    got="$(sha256sum "$file" | awk '{print $1}')"
  fi
  [ "$got" = "$want" ] || die "checksum mismatch for $file (got $got, want $want)"
}

# fetch_file <cache_dir> <dest_dir> <name> <url> <sha256|sha512:hash>
fetch_file() {
  local cache_dir="$1" dest_dir="$2" name="$3" url="$4" sum_spec="$5"
  local algo="${sum_spec%%:*}" hash="${sum_spec#*:}"
  local dest="$dest_dir/$name"
  mkdir -p "$dest_dir"
  if [ ! -f "$dest" ]; then
    if [ -n "$cache_dir" ] && [ -f "$cache_dir/$name" ]; then
      cp -f -- "$cache_dir/$name" "$dest"
    elif [ -n "$cache_dir" ] && [ -f "$cache_dir/downloads/$name" ]; then
      cp -f -- "$cache_dir/downloads/$name" "$dest"
    else
      note "downloading $name"
      curl -fL --retry 3 --connect-timeout 30 -o "$dest.part" "$url" || die "download failed: $url"
      mv -f -- "$dest.part" "$dest"
    fi
  fi
  verify_sha "$dest" "$hash" "$algo"
  printf '%s\n' "$dest"
}

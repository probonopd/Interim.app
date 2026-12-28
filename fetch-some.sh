#!/bin/bash
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# Gets only the named PROMs and disks, instead of everything upstream's
# fetch-resources.sh gets, and checks them against upstream's manifest.
# Usage: fetch-some.sh RESOURCES SOURCES NAME...
# NAME is a path below RESOURCES/restricted; contralto2/ROM means all PROMs.

set -euo pipefail

resources="$1"
sources="$2"
shift 2
staging="$resources/.some"

fail() {
  echo "fetch-resources: $*" >&2
  exit 1
}

sum_of() {
  if command -v sha256sum > /dev/null; then
    sha256sum "$1" | cut -d ' ' -f 1
  elif command -v shasum > /dev/null; then
    shasum -a 256 "$1" | cut -d ' ' -f 1
  else
    sha256 -q "$1"
  fi
}

rm -rf "$staging"
paths=()
for name in "$@"; do
  found=0
  while IFS=$'\t' read -r path url; do
    if [ "$path" != "$name" ] && [[ "$path" != "$name"/* ]]; then
      continue
    fi
    found=1
    pinned="$(awk -v p="restricted/$path" '$2 == p { print $1 }' "$resources/MANIFEST.sha256")"
    [ -n "$pinned" ] || fail "could not check $path: it is not in the manifest"
    echo "fetch-resources: downloading $path"
    mkdir -p "$staging/$(dirname "$path")"
    curl -fLsS --retry 3 --retry-delay 5 --compressed -o "$staging/$path" "$url" \
      || fail "could not download $url"
    [ "$(sum_of "$staging/$path")" = "$pinned" ] || fail "$url does not have the pinned checksum"
    paths+=("$path")
  done < "$sources"
  [ "$found" = 1 ] || fail "could not find where to get $name"
done

# Only now, so that no half of the PROMs is ever taken for all of them.
for path in "${paths[@]}"; do
  mkdir -p "$resources/restricted/$(dirname "$path")"
  mv "$staging/$path" "$resources/restricted/$path"
done
rm -rf "$staging"

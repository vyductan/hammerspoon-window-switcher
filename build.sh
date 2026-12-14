#!/usr/bin/env zsh
set -euo pipefail

ROOT="${0:A:h}"
SDK="$(xcrun --show-sdk-path)"
PRIVATE_FW="$SDK/System/Library/PrivateFrameworks"

build_one() {
  local src="$1" out="$2"
  shift 2
  swiftc -O "$@" "$src" -o "${out}.new"
  mv -f "${out}.new" "$out"
  echo "built ${out#"$ROOT"/}"
}

build_one "$ROOT/bin/focuswin.swift" "$ROOT/bin/focuswin" -F "$PRIVATE_FW" -framework SkyLight
build_one "$ROOT/bin/symhotkey.swift" "$ROOT/bin/symhotkey" -framework CoreGraphics
build_one "$ROOT/tests/cmdtab-latency.swift" "$ROOT/tests/cmdtab-latency" -F "$PRIVATE_FW" -framework SkyLight -framework Cocoa
build_one "$ROOT/tests/cmdtab-tap.swift" "$ROOT/tests/cmdtab-tap" -framework CoreGraphics

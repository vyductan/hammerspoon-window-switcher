#!/usr/bin/env zsh
set -euo pipefail

ROOT="${0:A:h}"

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "missing required tool: $1 (install with: brew install $2)" >&2
    exit 1
  fi
}

require_cmd luac lua
require_cmd shellcheck shellcheck

"$ROOT/build.sh"
"$ROOT/bin/focuswin" --selftest

luac -p "$ROOT/init.lua" "$ROOT/tests/blip.lua"
echo "luac ok"

zsh -n "$ROOT/build.sh" "$ROOT/install.sh" "$ROOT/check.sh" "$ROOT"/tests/*.sh
echo "zsh syntax ok"

shellcheck -s bash "$ROOT/build.sh" "$ROOT/install.sh" "$ROOT/check.sh"
echo "shellcheck ok"

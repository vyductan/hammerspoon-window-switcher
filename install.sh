#!/usr/bin/env zsh
set -euo pipefail

ROOT="${0:A:h}"
TARGET="$HOME/.hammerspoon"

"$ROOT/build.sh"

if [[ -L "$TARGET" && "$(readlink "$TARGET")" == "$ROOT" ]]; then
  echo "symlink already up to date: $TARGET -> $ROOT"
else
  if [[ -e "$TARGET" || -L "$TARGET" ]]; then
    BACKUP="${TARGET}.bak.$(date +%Y%m%d-%H%M%S)"
    mv "$TARGET" "$BACKUP"
    echo "backed up existing $TARGET -> $BACKUP"
  fi
  ln -s "$ROOT" "$TARGET"
  echo "linked $TARGET -> $ROOT"
fi

if [[ -d "$ROOT/.git" ]]; then
  git -C "$ROOT" config core.hooksPath .githooks
  echo "configured git hooksPath -> .githooks"
fi

if command -v hs >/dev/null 2>&1 && pgrep -x Hammerspoon >/dev/null 2>&1; then
  hs -c 'hs.timer.doAfter(0.2, hs.reload) return "reloading"' >/dev/null
  echo "reloaded Hammerspoon"
fi

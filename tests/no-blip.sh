#!/bin/zsh
# ⌘Tab across Spaces must not flash the app's window on the Space we're leaving.
# Setup: window H (e.g. an IDE) on Space 1 with a window of app X behind it; window T of
# app X on Space 2. ⌘Tab H→T and back must focus only T / H — no blip of X's other window.
# Usage: no-blip.sh <H> <T> [runs]
cd "${0:A:h}"
H=$1; T=$2; RUNS=${3:-3}
q() { timeout 8 hs -c "$1" </dev/null 2>/dev/null | grep -v '^-- ' }
B='dofile(hs.configdir.."/tests/blip.lua")'
red=0

# put focus on $1 for real (retry: macOS drops some cross-Space focus calls)
goTo() {
  for i in 1 2 3; do
    q "$B.run($1,'skylightThenFocus')" >/dev/null; sleep 2
    [[ $(q "$B.report()") == landed=true* ]] && return 0
  done
  echo "setup: could not reach $1"; exit 2
}
goTo $T; goTo $H
for r in $(seq $RUNS); do
  for dest in $T $H; do
    q "$B.run($dest,'none')" >/dev/null; ./cmdtab-tap 1; sleep 2.5
    out=$(q "$B.report()")
    [[ $out == "landed=true blips=0"* ]] && v=GREEN || { v=RED; red=1; }
    echo "run $r ⌘Tab → $dest: $v  $out"
  done
done
exit $red

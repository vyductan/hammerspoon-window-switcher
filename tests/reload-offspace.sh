#!/bin/zsh
# After a reload (same as login), a window on another Space must come back into the ⌘Tab
# list as soon as its Space is visited — without focusing it — at its old rank.
# Usage: reload-offspace.sh <homeWindow> <olderHomeWindow> <offWindow> <visitApp>
#   homeWindow, olderHomeWindow: two windows on the current Space
#   offWindow: a window on another Space; order before reload: home, off, olderHome
#   visitApp:  app (name) with a window on that Space; opening it visits the Space
cd "${0:A:h}"
H=$1; X=$2; A=$3; VISIT=$4
q() { timeout 8 hs -c "$1" </dev/null 2>/dev/null | grep -v '^-- ' }
blip='dofile(hs.configdir.."/tests/blip.lua")'
goTo() { for i in 1 2 3; do q "$blip.run($1,'skylightThenFocus')" >/dev/null; sleep 2
  [[ $(q "$blip.report()") == landed=true* ]] && return 0; done; echo "setup: can't reach $1"; exit 2; }
pos() { local m=($(q 'return switcherDebug(0)')); local i=${m[(i)$1]}; (( i <= ${#m} )) && echo $i || echo 0; }

goTo $X; goTo $A; goTo $H                       # order: H, A, X
echo "before reload: A=$(pos $A) X=$(pos $X)"
q 'hs.timer.doAfter(0.3, hs.reload) return 1' >/dev/null; sleep 5
echo "after reload:  A=$(pos $A) X=$(pos $X)   (0 = not in the ⌘Tab list)"
open -a "$VISIT"; sleep 2.5                     # visit A's Space without focusing A
pa=$(pos $A); px=$(pos $X)
echo "after visit:   A=$pa X=$px"
goTo $H
red=0
(( pa > 0 )) && echo "PASS window on the visited Space is back" || { echo "FAIL window on the visited Space is back"; red=1; }
(( pa > 0 && pa < px )) && echo "PASS old rank kept (A before older X)" || { echo "FAIL old rank kept (A before older X)"; red=1; }
exit $red

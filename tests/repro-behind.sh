#!/bin/zsh
# Repro: Claude in front of Chrome A (same Space) → go to Chrome B on another Space
# → ⌘Tab back to Claude → MRU must be [Claude, Chrome B, ...], not Chrome A second.
# Usage: repro-behind.sh <claudeId> <chromeBehindId> <chromeOtherSpaceId> [runs]
cd "${0:A:h}"
C=$1; A=$2; B=$3; RUNS=${4:-3}
hsq() { timeout 5 hs -c "$1" </dev/null 2>/dev/null | grep -v '^-- ' }
focusId() { hsq "for _,w in ipairs(windowWatcher:getWindows()) do if w:id()==$1 then w:focus() return 'ok' end end return 'missing $1'" >/dev/null }

red=0
for r in $(seq $RUNS); do
  focusId $A; sleep 1.2; focusId $C; sleep 1.2        # Claude in front, Chrome A right behind
  focusId $B; sleep 1.5                               # over to Chrome B on the other Space
  ./cmdtab-tap 1; sleep 2.5                           # ⌘Tab back to Claude (incl. 1s retry)
  mru=($(hsq 'return switcherDebug()'))
  focused=$(hsq 'local f=hs.window.focusedWindow() return f and f:id()')
  [[ $focused == $C ]] || { sleep 2; late=$(hsq "local f=hs.window.focusedWindow() return f and f:id()"); echo "   late check +2s: focused=$late"; }
  if [[ $focused == $C && $mru[2] == $B ]]; then v=GREEN; else v=RED; red=1; fi
  echo "run $r: $v  focused=$focused  mru=${mru[1,4]}  (want $C $B …)"
done
exit $red

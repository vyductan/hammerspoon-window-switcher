#!/bin/zsh
# Hiding an app must not drop its windows on *other* Spaces from the ⌘Tab list,
# and ⌘Tab-ing to such a window afterwards must still reach it.
# Usage: hide-offspace.sh <offSpaceWindow> <otherAppWindowHere> [runs]
#   offSpaceWindow: a window on another Space whose app also has a window on this one
cd "${0:A:h}"
X=$1; O=$2; RUNS=${3:-2}
hsq() { timeout 5 hs -c "$1" </dev/null 2>/dev/null | grep -v '^-- ' }
inMru() { hsq "return tostring(switcherDebug(0):find('%f[%d]$X%f[%D]') ~= nil)" }
red=0
for r in $(seq $RUNS); do
  [[ $(inMru) == true ]] || { echo "setup: $X not tracked — visit its Space first"; exit 2; }
  hsq "for _,w in ipairs(windowWatcher:getWindows()) do if w:id()==$O then w:focus() end end" >/dev/null; sleep 1.2
  hsq "local w for _,x in ipairs(windowWatcher:getWindows()) do if x:id()==$X then w=x end end
       local a = w and w:application() if a then a:hide() return 'hid '..a:name() end return 'no app'"
  sleep 1.5
  hsq "for _,a in ipairs(hs.application.runningApplications()) do if a:isHidden() then a:unhide() end end" >/dev/null
  sleep 1.5
  tracked=$(inMru)
  if [[ $tracked == true ]]; then echo "run $r: GREEN  $X still in ⌘Tab list after hide+unhide"
  else echo "run $r: RED    $X dropped from ⌘Tab list after hide+unhide"; red=1; break; fi
done
exit $red

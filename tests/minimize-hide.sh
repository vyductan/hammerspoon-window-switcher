#!/bin/zsh
# Minimized (⌘M) and hidden (⌘H) windows sink to the end of the MRU, Windows-style:
# a quick ⌘Tab skips them, holding ⌘ and tabbing down to one restores it.
# Usage: minimize-hide.sh <windowA> <windowB> <otherAppWindow>
#   A, B: two windows of one app on the current Space (B gets minimized, then the app hidden)
#   other: a window of a different app on the current Space
cd "${0:A:h}"
A=$1; B=$2; O=$3
hsq() { timeout 5 hs -c "$1" </dev/null 2>/dev/null | grep -v '^-- ' }
win() { echo "local w; for _,x in ipairs(windowWatcher:getWindows()) do if x:id()==$1 then w=x end end"; }
focusId() { hsq "$(win $1) if w then w:focus() end" >/dev/null }
focused() { hsq 'local f=hs.window.focusedWindow() return f and f:id()' }
mruAll() { hsq 'return switcherDebug(0)' }
red=0
verdict() { # name condition-result details
  if [[ $2 == 1 ]]; then echo "PASS $1  $3"; else echo "FAIL $1  $3"; red=1; fi
}
restore() {
  hsq "$(win $B) if w and w:isMinimized() then w:unminimize() end" >/dev/null
  hsq "$(win $A) if w then w:application():unhide() end" >/dev/null
  sleep 0.8
}

# 1. minimize the current window: quick ⌘Tab must not bring it back
restore
focusId $A; sleep 1.2; focusId $O; sleep 1.2; focusId $B; sleep 1.2
hsq "$(win $B) w:minimize()" >/dev/null; sleep 1.5
m=($(mruAll))
verdict "minimized window sinks to the end" $(( m[-1] == B )) "mru=${m[*]}"
before=$(focused)
./cmdtab-tap 1; sleep 1.5
still=$(hsq "$(win $B) return tostring(w and w:isMinimized())")
verdict "quick ⌘Tab skips the minimized window" $([[ $still == true ]] && echo 1 || echo 0) "from=$before now=$(focused) minimized=$still"

# 2. hold ⌘ and tab down to it: it comes back
m=($(mruAll)); pos=${m[(i)$B]}
./cmdtab-tap $((pos - 1)); sleep 1.5
verdict "⌘Tab×$((pos - 1)) down the list restores it" $(( $(focused) == B )) "focused=$(focused)"

# 3. hide the app: all its windows sink, quick ⌘Tab goes elsewhere
restore
focusId $A; sleep 1.2; focusId $B; sleep 1.2; focusId $O; sleep 1.2
hsq "$(win $A) w:application():hide()" >/dev/null; sleep 1.5
m=($(mruAll)); n=${#m}
k=$(hsq "$(win $A) local pid, c = w:application():pid(), 0
  for _,x in ipairs(windowWatcher:getWindows()) do local a=x:application() if x:isStandard() and a and a:pid()==pid then c=c+1 end end return c")
pa=${m[(i)$A]}; pb=${m[(i)$B]}
# all k windows of the hidden app are the last k entries, and B (focused before A... after A) keeps its place relative to A
verdict "hidden app's windows sink, order kept" $(( pa > n - k && pb > n - k && pb < pa )) "mru=${m[*]}  (app has $k windows)"
./cmdtab-tap 1; sleep 1.5
hidden=$(hsq "$(win $A) return tostring(w and w:application():isHidden())")
verdict "quick ⌘Tab skips the hidden app" $([[ $hidden == true ]] && echo 1 || echo 0) "now=$(focused) hidden=$hidden"

restore
exit $red

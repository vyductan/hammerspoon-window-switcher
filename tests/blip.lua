-- Measure focus "blips" while switching to a window on another Space.
-- From the hs CLI:  dofile(hs.configdir.."/tests/blip.lua").run(targetId, "variant")
-- then, ~2s later: dofile(hs.configdir.."/tests/blip.lua").report()
-- A blip = any window other than the target getting focus after the switch starts.
local M = {}
local FOCUSWIN = hs.configdir .. "/bin/focuswin"

local function find(id)
  for _, w in ipairs(windowWatcher:getWindows()) do if w:id() == id then return w end end
end

M.variants = {
  -- what focus() does today for another Space
  focus = function(w) w:focus() end,
  -- just log: the switch is triggered from outside (e.g. ./cmdtab-tap)
  none = function() end,
  -- the switcher's own focus() on its MRU object, without a keypress
  switcher = function(w) switcherFocusId(w:id()) end,
  -- make it main + raise it inside the app before the app comes forward
  raiseFirst = function(w) w:becomeMain(); w:raise(); w:application():activate() end,
  -- SkyLight front-process by window id (AltTab), after AX raise
  skylight = function(w)
    w:becomeMain(); w:raise()
    hs.task.new(FOCUSWIN, nil, { tostring(w:application():pid()), tostring(w:id()) }):start()
  end,
  -- SkyLight first (app comes forward with the target as key, no Space move), then focus()
  -- once the helper is done, which should only need to slide to the target's Space
  skylightThenFocus = function(w)
    w:becomeMain(); w:raise()
    hs.task.new(FOCUSWIN, function() w:focus() end,
      { tostring(w:application():pid()), tostring(w:id()) }):start()
  end,
}

function M.run(id, variant)
  local w = find(id)
  if not w then return "target " .. id .. " not found" end
  blipLog, blipT0, blipTarget = {}, hs.timer.absoluteTime(), id
  blipFn = function(x)
    blipLog[#blipLog + 1] = string.format("%4.0fms %s %d", (hs.timer.absoluteTime() - blipT0) / 1e6,
      x:application():name(), x:id())
  end
  windowWatcher:subscribe(hs.window.filter.windowFocused, blipFn)
  M.variants[variant](w)
  return "started " .. variant
end

function M.report()
  windowWatcher:unsubscribe(hs.window.filter.windowFocused, blipFn)
  local blips = 0
  for _, l in ipairs(blipLog) do if not l:find(" " .. blipTarget .. "$") then blips = blips + 1 end end
  local f = hs.window.focusedWindow()
  local w = find(blipTarget)
  local onScreen = w ~= nil and (hs.spaces.windowSpaces(w) or {})[1] == hs.spaces.focusedSpace()
  return string.format("landed=%s blips=%d  [%s]", tostring(f ~= nil and f:id() == blipTarget and onScreen), blips,
    table.concat(blipLog, " | "))
end

return M

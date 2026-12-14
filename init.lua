-- Windows-style ⌘Tab: switch by *window*, most-recently-used first.
--   ⌘Tab (tap)        → back to the previous window (even same app)
--   hold ⌘, Tab Tab…  → step further back; ⇧ steps forward
--   release ⌘         → focus the selected window
--   Esc while holding → cancel

require("hs.ipc") -- lets the `hs` CLI talk to this config (reload, debug)

local SWITCH_MOD = "cmd"   -- set to "alt" if macOS won't let us take over ⌘Tab
local SHOW_DELAY = 0.15    -- seconds held before the list appears (quick taps stay silent)

-- The event tap alone can't stop the native switcher (WindowServer handles ⌘Tab itself),
-- so turn it off while this config runs and hand it back when Hammerspoon quits.
local SYMHOTKEY = hs.configdir .. "/bin/symhotkey"
if SWITCH_MOD == "cmd" then
  hs.execute(SYMHOTKEY .. " off")
  hs.shutdownCallback = function()
    hs.execute(SYMHOTKEY .. " on")
    if saveOrder then saveOrder() end
    if focusHelper then focusHelper:terminate() end
  end
end

local types = hs.eventtap.event.types
local keys = hs.keycodes.map

-- Own MRU cache, fed by focus events. Querying window.filter on keypress took ~3s
-- (AX calls under memory pressure), which made macOS time out and drop the tap.
windowWatcher = hs.window.filter.new():setDefaultFilter{}
local mru = {} -- hs.window objects, most recent first

local function forget(win)
  local id = win:id()
  for i, w in ipairs(mru) do
    if w == win or (id and w:id() == id) then table.remove(mru, i) return end
  end
end

-- Order survives reloads/logins: saved on shutdown, used to slot windows back in as macOS
-- reveals them (windows on other Spaces only show up once their Space is visited).
local SAVED_KEY = "switcher.mru"
local savedRank = {}
for i, id in ipairs(hs.settings.get(SAVED_KEY) or {}) do savedRank[id] = i end
local fresh = {} -- ids focused since startup: more recent than anything restored

function saveOrder() -- global: the shutdown hook above is defined before it
  local ids = {}
  for _, w in ipairs(mru) do ids[#ids + 1] = w:id() end
  hs.settings.set(SAVED_KEY, ids)
end

local function promote(win)
  forget(win)
  table.insert(mru, 1, win)
  local id = win:id()
  if id then fresh[id] = true end
end

local function spaceOf(win) return (hs.spaces.windowSpaces(win) or {})[1] end

local function isVisibleSpace(space)
  for _, s in pairs(hs.spaces.activeSpaces() or {}) do -- keyed by screen UUID
    if s == space then return true end
  end
  return false
end

local function onVisibleSpace(win)
  local space = spaceOf(win)
  return space ~= nil and isVisibleSpace(space)
end

-- Only record a window once it has kept focus briefly, and never while a Space switch is
-- underway. Heading to Chrome B on another Space, macOS first names B (still off-screen),
-- then blips focus through Chrome A on the old Space for ~0.7s until the slide lands.
-- Recording that blip put A ahead of the window we actually came from.
local FOCUS_SETTLE = 0.25
local SWITCH_TIMEOUT = 2 -- stop waiting for a Space switch that never lands
local LANDING_CHECK = 1.0 -- slide takes ~0.4-0.7s; then see who actually holds focus
local pendingFocus
local switchTarget, switchDeadline

windowWatcher:subscribe(hs.window.filter.windowFocused, function(win)
  if not win:isStandard() then return end
  local now = hs.timer.secondsSinceEpoch()
  if switchTarget and now > switchDeadline then switchTarget = nil end

  local space = spaceOf(win)
  if space and not isVisibleSpace(space) then
    switchTarget, switchDeadline = space, now + SWITCH_TIMEOUT
    if pendingFocus then pendingFocus:stop() end
    -- macOS doesn't always send a second event once the slide lands, so check back
    pendingFocus = hs.timer.doAfter(LANDING_CHECK, function()
      pendingFocus = nil
      local cur = hs.window.focusedWindow()
      if not (cur and cur:id() == win:id() and onVisibleSpace(win)) then return end
      if switchTarget == space then switchTarget = nil end
      promote(win)
    end)
    return
  end
  if switchTarget then
    if space ~= switchTarget then return end -- blip on the Space we're leaving
    switchTarget = nil
  end

  if pendingFocus then pendingFocus:stop() end
  pendingFocus = hs.timer.doAfter(FOCUS_SETTLE, function()
    pendingFocus = nil
    local cur = hs.window.focusedWindow()
    if not (cur and cur:id() == win:id()) then return end
    promote(win)
  end)
end)
windowWatcher:subscribe(hs.window.filter.windowDestroyed, forget)

-- Windows-style: a minimized (⌘M) or hidden (⌘H) window drops to the end of the MRU, so a
-- quick ⌘Tab skips it; tabbing down to it still brings it back. Last one put away goes last.
local function isPutAway(win)
  local app = win:application()
  return win:isMinimized() or (app ~= nil and app:isHidden())
end

local function sink(win)
  forget(win)
  table.insert(mru, win)
end

windowWatcher:subscribe(hs.window.filter.windowMinimized, sink)

-- hiding acts on the whole app: sink all its windows together, keeping their order
windowWatcher:subscribe(hs.window.filter.windowHidden, function(win)
  local app = win:application()
  local pid = app and app:pid()
  if not pid then return sink(win) end
  local kept, sunk = {}, {}
  for _, w in ipairs(mru) do
    local a = w:application()
    table.insert((a and a:pid() == pid) and sunk or kept, w)
  end
  if #sunk == 0 then sunk = { win } end
  mru = table.move(sunk, 1, #sunk, #kept + 1, kept)
end)

-- Slot a window we haven't been tracking (just revealed by macOS) into place: after
-- everything focused this session, among restored windows by saved rank, put-away last.
local function adopt(win)
  local id = win:id()
  if not id then return end
  for _, w in ipairs(mru) do if w:id() == id then return end end
  if isPutAway(win) then return table.insert(mru, win) end
  local rank = savedRank[id] or math.huge
  local at = #mru + 1
  for i, w in ipairs(mru) do
    local wid = w:id()
    if isPutAway(w) or (not fresh[wid] and (savedRank[wid] or math.huge) > rank) then at = i break end
  end
  table.insert(mru, at, win)
end

local function adoptVisible()
  for _, w in ipairs(windowWatcher:getWindows(hs.window.filter.sortByFocusedLast)) do
    if w:isStandard() then adopt(w) end
  end
end

-- seed once, off the hot path
hs.timer.doAfter(0, adoptVisible)

-- visiting a Space reveals its windows to us; pick them up without needing a focus
spaceWatcher = hs.spaces.watcher.new(function() hs.timer.doAfter(0.6, adoptVisible) end)
spaceWatcher:start()

local switching, list, idx, alertId, showTimer = false, nil, 1, nil, nil

local function label(win)
  local app = win:application()
  local mark = win:isMinimized() and "↓ " or (app and app:isHidden()) and "◌ " or ""
  local text = mark .. (app and app:name() or "?") .. " — " .. (win:title() or "")
  return #text > 70 and text:sub(1, 67) .. "…" or text
end

local function render()
  if not list then return end
  if alertId then hs.alert.closeSpecific(alertId, 0) end
  local lines = {}
  for i, win in ipairs(list) do
    lines[#lines + 1] = (i == idx and "▶ " or "   ") .. label(win)
  end
  alertId = hs.alert.show(table.concat(lines, "\n"),
    { textFont = "Menlo", textSize = 14, fadeInDuration = 0, fadeOutDuration = 0 },
    hs.screen.mainScreen(), "")
end

-- Same Space → SkyLight helper (AltTab's method, instant).
-- Other Space → win:focus(). macOS takes ~0.5s to follow the app there, but it's the only
-- path that reliably switches: the helper and synthetic ⌃→ keystrokes were both ignored.
local FOCUSWIN = hs.configdir .. "/bin/focuswin"

-- One long-running helper for the session ("--serve": a "<pid> <wid>" line in, "ok"/"err"
-- out) instead of a fresh process per ⌘Tab, which cost ~100ms before anything moved.
local helperWaiting = {}

local function startHelper()
  for _, cb in ipairs(helperWaiting) do cb(false) end
  helperWaiting = {}
  focusHelper = hs.task.new(FOCUSWIN, function()
    for _, cb in ipairs(helperWaiting) do cb(false) end
    helperWaiting, focusHelper = {}, nil
  end, function(_, out)
    for line in (out or ""):gmatch("[^\n]+") do
      local cb = table.remove(helperWaiting, 1)
      if cb then cb(line == "ok") end
    end
    return true
  end, { "--serve" })
  focusHelper:start()
end

-- front the app by window id via SkyLight, then call done(ok)
local function skyFront(pid, id, done)
  if not (focusHelper and focusHelper:isRunning()) then startHelper() end
  table.insert(helperWaiting, done)
  focusHelper:setInput(pid .. " " .. id .. "\n")
end

local COMMIT_DELAY = 0.02 -- seconds after ⌘ is released before switching
local CROSS_SPACE_RETRY = 1.0 -- seconds; the Space slide alone takes ~0.4-0.7s
local focusGen = 0

local function focus(win)
  -- record it now: window.filter reports focus on another Space late, and a quick
  -- second ⌘Tab would otherwise pick the window we're already on
  promote(win)
  local app, id = win:application(), win:id()
  focusGen = focusGen + 1
  -- picked a window that was put away: bring it back first (unhide shows the whole app)
  if app and app:isHidden() then app:unhide() end
  if win:isMinimized() then win:unminimize() end
  if not (app and id) then return win:focus() end
  if not onVisibleSpace(win) then
    -- Plain focus() activates the app first, and macOS fronts the app's window on *this*
    -- Space (Chrome A behind the IDE) before sliding to the target (Chrome B). Making B
    -- main + raised and fronting it by window id via SkyLight first leaves focus() only
    -- the slide: measured 0 blips in 6/6 round trips vs 2 blips per switch before.
    win:becomeMain()
    win:raise()
    skyFront(app:pid(), id, function() win:focus() end)
    -- ~1 in 3 cross-Space focus() calls are silently dropped by macOS; retry once,
    -- unless another ⌘Tab has started since
    local gen = focusGen
    hs.timer.doAfter(CROSS_SPACE_RETRY, function()
      if gen ~= focusGen then return end
      local cur = hs.window.focusedWindow()
      -- after SkyLight the target can hold focus while still on its hidden Space
      if not (cur and cur:id() == id and onVisibleSpace(win)) then win:focus() end
    end)
    return
  end
  -- AltTab's order: front process → make key → raise. Raising first is ignored while the
  -- app is still in the background, leaving the old window on top.
  skyFront(app:pid(), id, function(ok)
    if not ok then return win:focus() end -- helper failed: fall back to the slow path
    win:raise()
  end)
end

local function stop(commit)
  if showTimer then showTimer:stop(); showTimer = nil end
  local snapshot, pick = commit and list, idx
  switching, list = false, nil
  -- leave the tap callback first, and let the ⌘ key-up settle: fronting Chrome by window
  -- id in the same instant as the release fell back to the old blip ~1 in 2 times
  hs.timer.doAfter(COMMIT_DELAY, function()
    if alertId then hs.alert.closeSpecific(alertId, 0); alertId = nil end
    if not snapshot then return end
    -- the snapshot may lag reality (late focus events): put the real current window first
    local cur = hs.window.focusedWindow()
    local curId = cur and cur:id()
    if curId and snapshot[1]:id() ~= curId then
      for i, w in ipairs(snapshot) do
        if w:id() == curId then table.remove(snapshot, i) break end
      end
      table.insert(snapshot, 1, cur)
    end
    local win = snapshot[math.min(pick, #snapshot)]
    if win and win:id() ~= curId then focus(win) end
  end)
end

switcherTap = hs.eventtap.new({ types.keyDown, types.flagsChanged }, function(e)
  local f = e:getFlags()

  if e:getType() == types.flagsChanged then
    if switching and not f[SWITCH_MOD] then stop(true) end
    return false
  end

  local key = e:getKeyCode()
  if switching and key == keys.escape then stop(false); return true end
  if key ~= keys.tab or not f[SWITCH_MOD] or f.ctrl or f.fn then return false end

  if not switching then
    if #mru < 2 then return true end
    list = table.move(mru, 1, #mru, 1, {}) -- snapshot: plain copy, no AX calls
    switching, idx = true, 1
    showTimer = hs.timer.doAfter(SHOW_DELAY, render)
  end

  idx = (idx - 1 + (f.shift and -1 or 1)) % #list + 1
  if alertId then hs.timer.doAfter(0, render) end
  return true -- swallow so the native app switcher doesn't open
end)
switcherTap:start()

-- macOS disables a tap that ever answers too slowly; turn it back on
tapWatchdog = hs.timer.doEvery(2, function()
  if not switcherTap:isEnabled() then print("[switcher] tap was disabled, restarting"); switcherTap:start() end
end)

hs.alert.show("⌘Tab switcher loaded")

-- debug: `hs -c 'return switcherDebug()'` → current MRU order (first n, default 5; 0 = all)
function switcherDebug(n)
  n = n or 5
  local o = {}
  for i, w in ipairs(mru) do if n == 0 or i <= n then o[#o + 1] = tostring(w:id()) end end
  return table.concat(o, " ")
end

-- test hook: run the switcher's own focus() on the MRU entry with this id (no keypress)
function switcherFocusId(id)
  for _, w in ipairs(mru) do if w:id() == id then focus(w) return "ok" end end
  return "not in mru"
end

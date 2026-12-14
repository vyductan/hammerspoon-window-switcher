# Hammerspoon ⌘Tab Window Switcher

Windows-style per-window MRU `⌘Tab` switcher for macOS, built with Hammerspoon Lua and native SkyLight Swift helpers.

## Features

- **Per-window MRU switching**: `⌘Tab` switches to the most recently used window (including windows of the same app), rather than only switching apps.
- **Instant quick tap**: Quick taps stay silent (`SHOW_DELAY = 0.15s`); holding `⌘` shows the window list (`⇧` steps backward, `Esc` cancels).
- **Minimized & hidden window handling**: Minimized (`⌘M`) and hidden (`⌘H`) windows sink to the end of the MRU and restore when explicitly tabbed to.
- **Cross-Space safe**: Preserves MRU across Spaces and reloads (`hs.settings`), avoids focus blips during Space transitions, and uses SkyLight for same-Space instant switching.

## Structure

- `init.lua` — Main Hammerspoon switcher config (eventtap, MRU cache, Space watcher, `focuswin --serve` lifecycle).
- `bin/focuswin.swift` — SkyLight front-process + make-key helper (`_SLPSSetFrontProcessWithOptions` + `SLPSPostEventRecordTo`), supporting one-shot `<pid> <wid>` and persistent `--serve` mode. Uses a finite off-content point `CGPoint(x: 300_000, y: 300_000)` in a zeroed `0x100`-byte record buffer so Qt/Electron apps (such as Telegram Desktop) do not trip `Q_ASSERT(!qIsNaN(value))`.
- `bin/symhotkey.swift` — Enables/disables macOS native `⌘Tab` and `⇧⌘Tab` symbolic hotkeys via `CGSSetSymbolicHotKeyEnabled`.
- `tests/` — Latency benchmarks and regression test scripts (`cmdtab-tap.swift`, `cmdtab-latency.swift`, `no-blip.sh`, `hide-offspace.sh`, `minimize-hide.sh`, `reload-offspace.sh`, `repro-behind.sh`).
- `build.sh` — Atomically compiles all Swift helpers and test binaries.
- `install.sh` — Runs `build.sh`, symlinks `~/.hammerspoon` to this directory, and reloads Hammerspoon if running.

## Setup & Rebuild

```zsh
./install.sh
```

To only rebuild the Swift binaries (safe while `focuswin --serve` is running):

```zsh
./build.sh
```

> **Note on Permissions:** macOS grants Accessibility permission to `/Applications/Hammerspoon.app`, not to `~/.hammerspoon`, so symlinking `~/.hammerspoon` to `apps/hammerspoon` preserves existing Accessibility permissions.

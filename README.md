# Hammerspoon ⌘Tab Window Switcher

Windows-style per-window MRU `⌘Tab` switcher for macOS, built with Hammerspoon Lua and native SkyLight Swift helpers.

## Features

- **Per-window MRU switching**: `⌘Tab` switches to the most recently used window (including windows of the same app), rather than only switching apps.
- **Instant quick tap**: Quick taps stay silent (`SHOW_DELAY = 0.15s`); holding `⌘` shows the window list (`⇧` steps backward, `Esc` cancels).
- **Minimized & hidden window handling**: Minimized (`⌘M`) and hidden (`⌘H`) windows sink to the end of the MRU and restore when explicitly tabbed to.
- **Cross-Space safe**: Preserves MRU across Spaces and reloads (`hs.settings`), avoids focus blips during Space transitions, and uses SkyLight for same-Space instant switching.

## Structure

- `init.lua` — Main Hammerspoon switcher config (eventtap, MRU cache, Space watcher, `focuswin --serve` lifecycle).
- `bin/focuswin.swift` — SkyLight front-process + make-key helper (`_SLPSSetFrontProcessWithOptions` + `SLPSPostEventRecordTo`), supporting one-shot `<pid> <wid>`, persistent `--serve`, and `--selftest` modes. Uses a finite off-content point `CGPoint(x: 300_000, y: 300_000)` in a zeroed `0x100`-byte record buffer so Qt/Electron apps (such as Telegram Desktop) do not trip `Q_ASSERT(!qIsNaN(value))`.
- `bin/symhotkey.swift` — Enables/disables macOS native `⌘Tab` and `⇧⌘Tab` symbolic hotkeys via `CGSSetSymbolicHotKeyEnabled`.
- `tests/` — Latency benchmarks and regression test scripts (`cmdtab-tap.swift`, `cmdtab-latency.swift`, `no-blip.sh`, `hide-offspace.sh`, `minimize-hide.sh`, `reload-offspace.sh`, `repro-behind.sh`).
- `build.sh` — Atomically compiles all Swift helpers and test binaries.
- `check.sh` — Runs `./build.sh`, `./bin/focuswin --selftest`, `luac -p`, `zsh -n`, and `shellcheck`.
- `install.sh` — Runs `build.sh`, symlinks `~/.hammerspoon` to this directory, enables `.githooks`, and reloads Hammerspoon if running.

## Setup & Rebuild

```zsh
./install.sh
```

To only rebuild the Swift binaries (safe while `focuswin --serve` is running):

```zsh
./build.sh
```

> **Note on Permissions:** macOS grants Accessibility permission to `/Applications/Hammerspoon.app`, not to `~/.hammerspoon`, so symlinking `~/.hammerspoon` to `apps/hammerspoon` preserves existing Accessibility permissions.

## Development & Debugging

- **Run all checks:** `./check.sh` compiles the Swift targets, validates the `CGSEventRecord` layout via `./bin/focuswin --selftest`, and checks Lua (`luac -p`) and shell scripts (`zsh -n`, `shellcheck`). `./install.sh` wires `.githooks/pre-commit` to run `./check.sh` automatically on commit.
- **Safe binary rebuilds:** Always build via `./build.sh` (compiles to `*.new` then swaps via `mv -f`). Never pass `-o bin/focuswin` directly to `swiftc` while `focuswin --serve` is executing on arm64.
- **Reload Hammerspoon from CLI:** Schedule reload asynchronously so the `hs` IPC connection is not dropped mid-call:
  ```zsh
  hs -c 'hs.timer.doAfter(0.2, hs.reload) return "reloading"'
  ```
- **Inspect runtime logs & script `hs -c`:** `hs -c` writes `-- Loading extension: ...` lines to stdout (filter with `grep -v '^-- '` when capturing IDs); inspect console errors via `hs -c 'return hs.console.getConsole()'`.

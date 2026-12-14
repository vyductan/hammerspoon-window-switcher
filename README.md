# Hammerspoon Window Switcher (⌘Tab)

[![CI](https://github.com/vyductan/hammerspoon-window-switcher/actions/workflows/ci.yml/badge.svg)](https://github.com/vyductan/hammerspoon-window-switcher/actions/workflows/ci.yml)
![macOS](https://img.shields.io/badge/macOS-Hammerspoon%20%2B%20Swift-0f172a?logo=apple)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

A lightweight, Windows-style **per-window MRU `⌘Tab` switcher** for macOS, built in **~500 lines of Hammerspoon Lua and native SkyLight Swift** (`init.lua` 335 lines, `bin/focuswin.swift` 137 lines, `bin/symhotkey.swift` 25 lines).

Instead of switching by application and hiding multiple windows of Chrome, VS Code, or terminals behind one icon, `⌘Tab` tracks **individual windows in most-recently-used order** — with silent zero-UI quick taps and crash-safe instant SkyLight focusing.

![Hammerspoon Window Switcher Demo](assets/demo.gif)

## Why this instead of AltTab?

[AltTab](https://alt-tab-macos.netlify.app/) is a great full-featured GUI switcher. Choose **hammerspoon-window-switcher** if you want:

- **Zero-UI quick taps (`< 150ms`)**: Tapping `⌘Tab` flips straight to your previous window (even inside the same app) with zero overlay flash.
- **No extra background app**: Runs directly inside your existing Hammerspoon config.
- **Small, hackable codebase (~500 lines)**: Easy to audit, tweak hotkeys/delays, and extend in plain Lua + Swift.
- **Crash-safe SkyLight focus**: Sends a finite off-content `CGPoint` so Qt 6 / Electron apps (such as Telegram Desktop) do not hit `Q_ASSERT(!qIsNaN(value))`.

## Features

- **Per-window MRU switching**: `⌘Tab` cycles through individual windows in focus history, including multiple windows of the same application.
- **Silent quick tap vs. hold overlay**: Releasing within `SHOW_DELAY = 0.15s` switches immediately with no HUD; holding `⌘` shows the centered MRU list (`▶`).
- **Minimized (`↓`) & hidden (`◌`) window handling**: Minimized (`⌘M`) and hidden (`⌘H`) windows automatically sink to the bottom of the MRU so quick taps skip them, while explicit tabbing restores and focuses them.
- **Cross-Space safe & blip-free**: Debounces focus events (`FOCUS_SETTLE = 0.25s`), suppresses macOS's transient focus blip during Space transitions, raises target windows via SkyLight before Space slides, and persists MRU order across Hammerspoon reloads via `hs.settings`.
- **Native `⌘Tab` takeover + clean restore**: Disables macOS's built-in symbolic hotkeys (`⌘Tab` / `⇧⌘Tab`) on load and automatically re-enables them in `hs.shutdownCallback`.
- **Same-Space instant focus without crashing Qt/Telegram**: Uses a persistent `focuswin --serve` child process (`_SLPSSetFrontProcessWithOptions` + `SLPSPostEventRecordTo`) instead of spawning a fresh Swift process or slow Accessibility calls per keypress.

## Controls

| Shortcut | Action |
| :--- | :--- |
| `⌘Tab` (quick tap `< 0.15s`) | Immediately switch to the previous window with no UI overlay |
| Hold `⌘` + `Tab` | Open the window list and step forward through MRU windows |
| Hold `⌘` + `⇧Tab` | Step backward through the window list |
| `Esc` (while holding `⌘`) | Cancel switching and keep focus on the current window |
| Release `⌘` | Focus and raise the highlighted window |

## Prerequisites

- **macOS** with **[Hammerspoon](https://www.hammerspoon.org/)** installed (`brew install --cask hammerspoon`)
- **Accessibility permission** enabled for `/Applications/Hammerspoon.app` in *System Settings → Privacy & Security → Accessibility*
- **Xcode Command Line Tools** (`swiftc` & macOS SDK):
  ```zsh
  xcode-select --install
  ```
- Optional (for running `./check.sh` / pre-commit checks):
  ```zsh
  brew install lua shellcheck
  ```

## Installation

```zsh
git clone https://github.com/vyductan/hammerspoon-window-switcher.git
cd hammerspoon-window-switcher
./install.sh
```

`./install.sh` compiles the Swift binaries (`./build.sh`), backs up any existing `~/.hammerspoon` directory or symlink (`~/.hammerspoon.bak.<timestamp>`), links `~/.hammerspoon` to your cloned folder, configures `.githooks`, and asynchronously reloads Hammerspoon if it is running.

> **Note on Permissions:** macOS grants Accessibility permission to `/Applications/Hammerspoon.app`, not to `~/.hammerspoon`, so symlinking `~/.hammerspoon` preserves existing Accessibility permissions.

## Configuration

Key timing and modifier settings live near the top of [`init.lua`](init.lua):

| Setting | Default | Description |
| :--- | :--- | :--- |
| `SWITCH_MOD` | `"cmd"` | Modifier key (`"cmd"` or `"alt"` if you want `⌥Tab` instead of taking over `⌘Tab`) |
| `SHOW_DELAY` | `0.15` | Seconds `⌘` must be held before the window list HUD renders |
| `COMMIT_DELAY` | `0.02` | Seconds after `⌘` key-up before sending SkyLight focus (lets key-up settle) |

Note: If you already maintain your own `~/.hammerspoon/init.lua`, require or merge this repository's `init.lua` logic rather than overwriting your existing config (`install.sh` backs up any pre-existing `~/.hammerspoon`).

## Uninstall / Restore Native `⌘Tab`

1. Quitting Hammerspoon automatically runs `hs.shutdownCallback` → `./bin/symhotkey on`, restoring macOS's native `⌘Tab` switcher.
2. If Hammerspoon exited unexpectedly and native `⌘Tab` is still off, re-enable it manually:
   ```zsh
   ./bin/symhotkey on
   ./bin/symhotkey status   # expects: 1=on 2=on
   ```
3. Remove the `~/.hammerspoon` symlink (or restore your `~/.hammerspoon.bak.*` backup).

## How It Works & Project Structure

- [`init.lua`](init.lua) — Eventtap (`⌘Tab` / `⇧⌘Tab` / `Esc`), MRU cache (`hs.window.filter`), minimized/hidden sinking, Cross-Space blip suppression & MRU persistence (`hs.settings`), and persistent `focuswin --serve` lifecycle.
- [`bin/focuswin.swift`](bin/focuswin.swift) — Native SkyLight helper calling `_SLPSSetFrontProcessWithOptions(..., wid, userGenerated)` (`0x200`) and `SLPSPostEventRecordTo` (`0x01` / `0x02` key-window activation bytes). Supports one-shot `<pid> <wid>`, persistent `--serve` (keeps switch latency low), and `--selftest` unit tests. Uses a finite off-content point `CGPoint(x: 300_000, y: 300_000)` in a zeroed `0x100`-byte record buffer (`0xf8` payload bytes) instead of `0xff` (`NaN`) so Qt 6 / Electron apps such as Telegram Desktop do not abort on `Q_ASSERT(!qIsNaN(value))`.
- [`bin/symhotkey.swift`](bin/symhotkey.swift) — Toggles macOS WindowServer symbolic hotkeys `1` (`⌘Tab`) and `2` (`⇧⌘Tab`) via `CGSSetSymbolicHotKeyEnabled`.
- [`tests/`](tests/) — Latency benchmarks and regression scripts (`cmdtab-tap.swift`, `cmdtab-latency.swift`, `no-blip.sh`, `hide-offspace.sh`, `minimize-hide.sh`, `reload-offspace.sh`, `repro-behind.sh`).
- [`build.sh`](build.sh) — Atomically compiles all 4 Swift binaries (`*.new` → `mv -f`).
- [`check.sh`](check.sh) — Runs `./build.sh`, `./bin/focuswin --selftest`, `luac -p`, `zsh -n`, and `shellcheck`.
- [`install.sh`](install.sh) — Builds binaries, links `~/.hammerspoon`, enables `.githooks`, and reloads Hammerspoon.

## Development & Debugging

- **Run full local checks:**
  ```zsh
  ./check.sh
  ```
  Compiles all Swift targets, validates the `CGSEventRecord` byte layout via `./bin/focuswin --selftest`, checks Lua bytecode syntax (`luac -p`), and lints shell scripts (`zsh -n`, `shellcheck`). `./install.sh` wires `.githooks/pre-commit` to run `./check.sh` automatically on commit.
- **Safe binary rebuilds:** Always build via `./build.sh` (compiles to `*.new` then atomically swaps via `mv -f`). Never pass `-o bin/focuswin` directly to `swiftc` while `focuswin --serve` is executing on Apple Silicon.
- **Reload Hammerspoon from CLI:** Schedule reload asynchronously so the `hs` IPC connection is not dropped mid-call:
  ```zsh
  hs -c 'hs.timer.doAfter(0.2, hs.reload) return "reloading"'
  ```
- **Inspect runtime logs & script `hs -c`:** `hs -c` writes `-- Loading extension: ...` lines to stdout (filter with `grep -v '^-- '` when capturing IDs); inspect console errors via:
  ```zsh
  hs -c 'return hs.console.getConsole()'
  ```

## License

[MIT](LICENSE)

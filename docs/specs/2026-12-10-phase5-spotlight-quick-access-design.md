# Phase 5: Spotlight & quick access — design

Approved 2026-12-10.

## Roadmap (agreed order)

| Phase | Theme | Items |
|---|---|---|
| 5 | Spotlight & quick access | clipboard history, window search, unit/base conversion, `>` commands, Claude button |
| 6 | Customization | more Settings, Control Center customization, mouse & cursor, slow/extra-smooth animations, named presets |
| 7 | Dynamic Island | round cut-out around island, IPC live activities, timer/stopwatch, mic/screen-share privacy dot |
| 8 | Mission Control & windows | Mission Control, focused-window quick actions, dock folder stack, lock screen media + lyrics |
| 9 | Wallpaper & visuals | Wallhaven tab, time-of-day tint/drift, squash-and-stretch, rim glow, CRT |

Dropped: screenshot thumbnail/recording pill (Unisic does it). Done already: Alt+Ctrl+S → `unisic --region`.

## Why

The user wants Aqua to do more day to day and be faster to drive from the keyboard. Phase 5 is the
cheapest set of daily-use wins, all built on the existing Spotlight.

## Goals

- **Clipboard history**: Super+V opens Spotlight in clipboard mode; typing `clip` in Spotlight does
  the same. Text and images listed newest first, filtered by the query. Enter/click pastes into the
  previously focused window. A delete key removes an entry.
- **Window search**: open Hyprland windows appear in Spotlight results (above apps when they match).
  Picking one focuses it, switching workspace.
- **Unit & base conversion**: e.g. `5 km to mi`, `100 f in c`, `2 gb to mb`, `0xff`, `255 to bin`.
  Result row copies on Enter, like the existing calc row.
- **`>` commands**: `>` prefix lists a fixed set of Aqua actions (lock, dnd, settings, wallpaper,
  control center, notifications, restart shell, sleep, reboot, power off), filtered by what follows.
- **Claude button**: a menu-bar button next to the Control Center toggle that opens `kitty claude`.

## Non-goals

- No pinning/favourites in clipboard history, no sync, no OCR.
- No user-defined `>` commands.
- No currency conversion (needs network).

## Anti-goals

- Copied passwords must not be stored (cliphist honours `CLIPBOARD_STATE=sensitive`).
- Spotlight must stay instant: no new long-running process inside Aqua.

## Constraints

- Restarts SIGKILL Quickshell, so child processes would be orphaned: the clipboard watcher runs from
  `hyprland.lua` exec-once, not from Aqua.
- Wayland: auto-paste needs `wtype` (new pacman dependency) to send Ctrl+V after the clipboard is set.
- Hyprland 0.57 Lua: focus a window with
  `hyprctl dispatch 'hl.dsp.focus({ window = "address:0x…" })'` (verified).

## Approaches

Clipboard paste:
- **A: copy only**, user presses Ctrl+V. No new dependency, one extra keystroke every time.
- **B: copy + auto-paste via wtype** (chosen by the user). Matches Win+V / Raycast.

Clipboard storage:
- **cliphist + `wl-paste --watch` from hyprland.lua** (chosen): installed already, survives shell restarts.
- Watcher as an Aqua `Process`: orphaned on SIGKILL restarts, duplicate watchers. Rejected.

Everything else has one sensible way: extend the existing `Launcher.qml` rows / `Apps.qml` helpers.

## Decided how

- `cliphist list` / `cliphist decode <id> | wl-copy` / `cliphist delete`; images shown via a decoded
  temp file thumbnail.
- Conversion logic lives in a pure JS file with a qmltestrunner test, like `lyricscore.js`.
- Window rows use `Hyprland.toplevels`.
- `>` commands call the same `Ui`/`Config`/`Wall` functions the IPC handler uses.
- Claude button: `Quickshell.execDetached([Config.terminal, "claude"])`, icon in the bar's right group.

## Left to the builder

Row icons, exact unit table, keyboard hint text, image thumbnail size, how long to wait before
`wtype` fires (focus must return to the target window first).

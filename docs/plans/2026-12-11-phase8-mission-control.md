# Phase 8 — Mission Control & windows (design + plan)

> Approved by myth in chat 2026-12-11: all four parts, Mission Control on Super+Tab.
> Executed inline (superpowers:executing-plans), one fresh review at the end.

## What
1. **Mission Control (Super+Tab).** Full-screen overlay on the focused monitor: dimmed, blurred
   wallpaper; a row of desktops (workspaces) across the top with live thumbnails; the current
   desktop's windows spread out in a grid, each a live picture (ScreencopyView of the toplevel)
   with its app icon and title. Windows fly from where they are into the grid and back.
   Click a window → focus it, close. Click a desktop → switch to it (stays open, shows its windows).
   Drag a window onto a desktop → move it there. Hover a window → close (×) button.
   Esc, Super+Tab again, or a click on empty space → close.
   Super+Tab used to be "next workspace"; it now opens Mission Control.
2. **Window quick actions.** Clicking (or right-clicking) the app name in the menu bar opens a
   menu for the focused window: Float / Tile, Fullscreen, Pin on all desktops (floating only),
   Move to Desktop 1…N (existing ones + a new one), Close Window. Targets the window by address,
   so it acts on the window that was focused when the menu opened.
3. **Dock stack.** A Downloads stack at the dock's right end, after a separator, like macOS.
   Click → a glass grid above it with the 12 newest files (image thumbnails, otherwise a file-type
   icon), click opens with xdg-open; footer "Open in Files". Settings → Dock: "Downloads stack"
   (on by default).
4. **Lock screen media + lyrics.** While something plays, a media card under the clock: art,
   title, artist, prev / play-pause / next; the synced lyrics block under it when Riff lyrics are
   available. Settings → Lock Screen: "Show media" (on by default).

**Out:** window previews in the dock, multiple stacks / stack folder picker, renaming desktops,
Mission Control across all monitors at once, keyboard navigation in Mission Control.

## Global constraints
- Tests: `cd ~/.config/quickshell/aqua && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests && python3 -m unittest discover -s tests`
- Hyprland window actions: `hyprctl dispatch 'hl.dsp.window.<float|fullscreen|pin|move|close>({ ..., window = "address:0x…" })'`
  (verified names; fullscreen takes `mode = "fullscreen", action = "toggle"`).
- Live tests act only on test windows I open (`kitty --title aquatest-…`), never on myth's windows.

## Review focus
- Mission Control opened with zero windows, with one window, with ~20 windows; a window closing
  or opening while it's open; a fullscreen window on the desktop.
- Drag onto the desktop the window is already on → no-op; drag released elsewhere → snaps back.
- Window menu when the focused window closes while the menu is open, or on an empty desktop.
- Downloads missing / empty / file names with spaces, quotes, newlines.
- Lock screen with no player, a player without art, lyrics off.

---

### Task 1: pure helpers — `services/mission.js`, `tests/tst_mission.qml`
- `grid(sizes [{w,h}], W, H, gap) → [{x,y,w,h}]`: picks the row count that makes windows
  largest; each window keeps its aspect ratio, never scales up past 1; rows centred; empty → [].
- `fileKind(name) → "image" | "video" | "audio" | "pdf" | "archive" | "text" | "file"` and
  `kindIcon(kind)` → freedesktop icon name.
- `parseRecent(text) → [{ path, name }]` from NUL-separated `find … -printf '%T@ %p\0'` output,
  newest first, max 12, skips hidden files.

### Task 2: Mission Control — `modules/mission/MissionControl.qml`, `Ui.missionOpen`,
GlobalShortcut `missionControl`, hyprland.lua Super+Tab → `aqua:missionControl`.
Live: open with 2 test windows → grid shows both with pictures; click one → focused; drag one to
desktop 2 → moved; Esc closes.

### Task 3: Window menu — `modules/bar/WindowMenu.qml`, `Ui.windowMenuOpen`, app name button.
Live: on a test window: Float toggles `floating`, Pin, Move to Desktop 2, Close.

### Task 4: Dock stack — Dock.qml stack item, `modules/dock/DockStack.qml`, `dockStack` setting.
Live: screenshot the open stack; click a file opens it (a test file in Downloads, removed after).

### Task 5: Lock screen media — LockContent.qml card, `lockMedia` setting.
Live: lock preview screenshot with music playing.

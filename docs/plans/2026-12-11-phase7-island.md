# Phase 7 — Island: cut-out, privacy dot, timer (design + plan)

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans. Approved by myth in chat 2026-12-11.

**Goal:** an optional rounded cut-out in the menu bar around the island, a privacy dot (mic / screen
share / recording), and a countdown timer started from Spotlight and shown on the island.

**Out:** live activities, several timers, stopwatch, camera detection.

## Global constraints
- Tests: `cd ~/.config/quickshell/aqua && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests && python3 -m unittest discover -s tests`
- New settings (Settings → Dynamic Island): `islandCutout` (false), `islandPrivacy` (true).
- Sounds via `pw-play` (Sfx), never Qt SoundEffect. Notifications via `notify-send`.
- Live checks with the virtual-pointer helper; no typing into terminals.

## Review focus
- Timer end time in the past after a restart (machine asleep) → fires once on start, then clears.
- Island priority: OSD and notification peeks still win over the timer; the expanded player too.
- Cut-out while the island is hidden (Settings) or the player is expanded (taller than the bar).
- `pactl` missing or failing → no dot, no errors.
- Spotlight queries like "timer" alone or "10 timers" must not offer a timer.

---

### Task 1: pure helpers — `services/island.js`, `tests/tst_island.qml`
- `parseTimer(q) → seconds | null`: "timer 10m", "timer 10 min", "10 min timer", "10m timer",
  "timer 1h30m", "timer 90s", "timer 1:30" (m:ss), "timer 5" (minutes); 1 s … 24 h, else null.
- `fmtTimer(s) → "9:59" | "1:02:03"` (ceil to whole seconds, never negative).
- `micApps(outputs, sources) → [names]`: from `pactl -f json list source-outputs` / `sources`;
  outputs whose source name ends in `.monitor` don't count; names from `application.name`,
  de-duplicated.
- Commit `feat(island): timer parsing and mic detection helpers`.

### Task 2: Timer
- `services/Countdown.qml` singleton: `running`, `paused`, `left` (s), `total`; `start(sec)`,
  `togglePause()`, `cancel()`. Persists `timerEnd` (epoch ms, 0 = none), `timerTotal`,
  `timerPausedLeft` in Config. Ticks with a 250 ms Timer while running. At 0: Sfx chime
  (new `assets/sounds/timer.wav`, generated), notify "Timer done", clear.
- Spotlight: when `parseTimer(query)` is not null, the first row is "Start a 10 min timer" (↵).
- Island mode `timer` after `player`, before `media`: size 196×26; left a progress ring, right
  the time; hover shows pause / cancel buttons.
- Live: start 5 s from Spotlight (temporary IPC call of the same function), island shows it,
  chime + notification, restart mid-timer keeps it.
- Commit `feat(island): countdown timer`.

### Task 3: Privacy dot
- `services/Privacy.qml`: `mic` (bool) + `micApps`, from `pactl subscribe` events (debounced
  re-query); `screencast` from Hyprland's `screencast` events; `recording` = Recorder.recording.
- Island: 7 px dot 8 px right of the pill, green `#30d158` for mic, orange `#ff9f0a` for
  screencast/recording (orange wins); fades in/out; off with `islandPrivacy`.
- Live: dot green with Discord's mic open; orange while recording 2 s.
- Commit `feat(island): privacy indicator`.

### Task 4: Cut-out
- Island exposes its live pill geometry (`pillW`, `pillH`, `pillY`, `shown`).
- Bar background (only the glass, not the content) gets a MultiEffect inverted mask: a pill
  `pillW + 2·5` × `pillH + 2·5`, centred, top at `pillY − 5`, radius half its height (max 22).
  Off when `islandCutout` is off or the island is hidden.
- Settings → Dynamic Island: "Cut-out in the menu bar", "Privacy indicator".
- Live: screenshot idle, media and timer states with the cut-out on; toggle off restores the bar.
- Commit `feat(island): optional menu bar cut-out`.

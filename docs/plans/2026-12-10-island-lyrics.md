# Island Lyrics Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show Riff's line- and word-synced lyrics in Aqua's expanded Dynamic Island, animated by the shell.

**Architecture:** A Riff plugin sends the lyric sheet once per track plus clock syncs to a tiny localhost listener that the shell runs; a `Lyrics` singleton turns that into state; a pure-JS core does the timing math; the island draws a lyrics block between the art row and the progress bar.

**Tech Stack:** Quickshell 0.3.2 / QML (Qt 6), `.pragma library` JS, Python 3 stdlib (`http.server`), Riff plugin JS, `qmltestrunner`, `python3 -m unittest`.

**Spec:** `/home/myth/.config/quickshell/aqua/docs/specs/2026-12-10-island-lyrics-design.md`

Root below = `~/.config/quickshell/aqua`. Not a git repo: **no commits**. Task 0 takes a backup instead.

## Global Constraints

- Lyrics only when `Media.active?.identity === "Riff"`, a sheet is present, `Config.o.islandLyrics` is true, and a sync arrived within the last 5 s.
- Port `47380` on `127.0.0.1`; required header `X-Aqua-Lyrics: 1`; body ≤ 256 KB; never answer `OPTIONS`.
- All times in messages are **seconds** (float).
- Gaps shown as dots when ≥ 4 s with no line.
- Current line: bold Inter ~17 px, up to 2 wrapped lines; next line: Theme.textDim ~15 px, 1 line, elided. Fixed block height.
- Word fill: dim (Theme.textFaint) → white, left to right, progress `clamp((t − w.t) / w.d, 0, 1)`. Line-synced lines (`words: []`) turn white at once.
- No new windows. The frame clock runs only while expanded + available + playing.
- Collapsed island and the no-lyrics expanded player are pixel-identical to today.
- Restart the shell only by SIGKILL on every `qs list --all` PID, then `qs -c aqua -d`. Never `pkill -f`.

## Message schema (shared by Tasks 1–4)

```
sheet: { type:"sheet", id:string, title:string, artist:string,
         lines:[ { t:number, end:number|null, text:string,
                   words:[ { w:string, t:number, d:number } ] } ] }   // lines sorted by t
sync:  { type:"sync", id:string, pos:number, rate:number, playing:boolean }
clear: { type:"clear" }
```

## Review Focus

1. **Track change while lyrics load late or get replaced** (word-timed lyrics arrive after line-timed ones): island must never show the previous song's sheet and must switch to the upgraded sheet. Test in Task 2 (`test_replacedLyricsResendSheet`, `test_trackChangeSendsClearFirst`).
2. **Shell restarted while Riff keeps playing**: lyrics come back within ~1 s with no user action (409 → resend). Tests in Task 1 (`test_sync_unknown_id_409`) and Task 2 (`test_409ResendsSheet`).
3. **Seek, pause and playback speed**: fill jumps to the right word on seek, freezes on pause, runs at 1.25× when sped up. Tests in Task 3 (`test_clockPaused`, `test_clockRate`) and Task 2 (`test_seekSendsSync`).
4. **Riff closed / plugin disabled mid-song**: lyrics disappear within 5 s and the player shrinks back. Test in Task 4 (manual: stop sending, check `available` flips).
5. **Odd lyric data**: ms vs s word times, words without `end`, empty/whitespace lines, gap lines, plain unsynced lyrics → normalized or `null`. Tests in Task 2 (`test_normalize*`).

---

### Task 0: Backup

- [ ] **Step 1:** `tar -C ~/.config/quickshell -czf ~/aqua-backup-2026-12-10.tar.gz aqua` → file exists, non-empty.

---

### Task 1: Bridge listener

**Files:**
- Create: `services/lyrics-bridge.py`
- Test: `tests/test_lyrics_bridge.py`

**Interfaces:**
- Produces: `python3 services/lyrics-bridge.py [port]` (default 47380). Prints each accepted message as one compact JSON line to stdout, flushed. Responses: `204` accepted; `409` sync whose `id` ≠ last sheet id (also when no sheet yet); `400` bad JSON / unknown type; `403` missing header; `413` too big; `404` other paths; `OPTIONS` → `405`, no CORS headers ever. `clear` forgets the last sheet id. Exit code 2 with a stderr line if the port is taken.

- [ ] **Step 1: Write failing tests** (`unittest`, start the script as a subprocess on a free port, read stdout lines):
  - `test_sheet_then_sync_prints_both` → two stdout lines, `type` "sheet" then "sync", status 204 each.
  - `test_sync_unknown_id_409` → sync before any sheet = 409, nothing printed.
  - `test_clear_forgets_sheet` → sheet, clear, sync(same id) = 409.
  - `test_missing_header_403`, `test_options_405_no_cors` (no `Access-Control-*` header in response), `test_body_too_big_413` (257 KB), `test_bad_json_400`.
  - `test_port_in_use_exits_2`.
- [ ] **Step 2:** `python3 -m unittest tests/test_lyrics_bridge.py -v` → FAIL (script missing).
- [ ] **Step 3:** Implement with `http.server.ThreadingHTTPServer` bound to `127.0.0.1`; `print(json.dumps(msg, separators=(",",":")), flush=True)`; silence `log_message`.
- [ ] **Step 4:** Rerun → all PASS.

---

### Task 2: Riff plugin

**Files:**
- Create: `extras/riff-aqua-lyrics.js`
- Test: `tests/tst_riffplugin.qml` (+ `tests/riffplugin_harness.js`)

**Interfaces:**
- Consumes: message schema; bridge at `http://127.0.0.1:47380/`.
- Produces: a Riff plugin file (header `@name Aqua Lyrics`, `@author myth`, `@version 1.0.0`, `@description Sends synced lyrics to the Aqua Dynamic Island`). Its body returns `{ stop(), normalizeSheet, tick }` (the last two only for tests). It only uses these free names, so the harness can inject them as `new Function` parameters: `Riff, plugin, window, fetch, setInterval, clearInterval, localStorage`.
- `normalizeSheet(syncedLyrics: array, track: object) -> sheet | null`
  - drop `isGap` lines and lines with empty/whitespace text; keep lines with finite `time >= 0`; null if none remain (covers plain lyrics, `time: -1`).
  - `end`: line `end` if > t, else null.
  - words from `line.words` when it is an array: text = `word ?? text ?? words`; start from `startTimeMs/1000`, else `start`, `time`, `startTime` through Riff's rule (`num > 1000 && |num/1000 − lineT| < |num − lineT|` ⇒ ms). `d` = `end − t` if `end` is valid (same unit rule), else next word's `t − t`, else (line end ?? next line t ?? t+2) − t; minimum 0.05. Words with no valid start → whole line gets `words: []`.
  - `id` = `${trackKey}#${lines.length}:${firstT}:${lastT}:${wordCount}`; `trackKey` = `window.getTrackCanonicalId?.(track) || track.id || (artist:title lowercased)`.
- Offset: `localStorage['riff_lyrics_offsets']` JSON, key = trackKey, clamp ±60 s, default 0. `pos = audio.currentTime + offset`.
- `tick()`: run every 500 ms. If `window.state.syncedLyrics` reference or computed id changed → send `sheet` (or `clear` if null). Every 2nd tick (≈1 s) with a sheet → send `sync`.
- Events: `trackchange` → send `clear` immediately and reset; `play`, `pause` and audio `seeked`, `ratechange` → send `sync` now. On sync response 409 → resend sheet then sync. Fetch errors ignored. Header `X-Aqua-Lyrics: 1`, `Content-Type: application/json`.
- `stop()` sends `clear`, clears interval, removes audio listeners and `Riff.on` subscriptions.

- [ ] **Step 1: Write failing tests** in `tst_riffplugin.qml` (`TestCase`; the harness loads the file text via `XMLHttpRequest` with `QML_XHR_ALLOW_FILE_READ=1`, builds stubs: `Riff.on` records callbacks, `Riff.audio()` returns a stub with `currentTime`, `playbackRate`, `paused`, `addEventListener`; `fetch` records `{url, headers, body}` and returns a configurable status; `setInterval` records the callback):
  - `test_normalizeMsWords` (word `start: 12345` on a line at t=12 → 12.345)
  - `test_normalizeSecondsWords`, `test_normalizeWordWithoutEnd` (d from next word), `test_normalizeDropsGapAndBlank`, `test_normalizePlainIsNull` (`time: -1`), `test_normalizeLineOnlyHasEmptyWords`
  - `test_offsetApplied` (offset 1.5 in localStorage → sync `pos` = currentTime + 1.5), `test_offsetClamped` (99 → 60)
  - `test_trackChangeSendsClearFirst`, `test_replacedLyricsResendSheet` (swap `state.syncedLyrics` array → new `sheet` on next tick)
  - `test_seekSendsSync`, `test_409ResendsSheet`, `test_headerPresent`, `test_stopSendsClear`
- [ ] **Step 2:** `QML_XHR_ALLOW_FILE_READ=1 qmltestrunner -input tests/tst_riffplugin.qml` → FAIL.
- [ ] **Step 3:** Implement the plugin.
- [ ] **Step 4:** Rerun → all PASS.

---

### Task 3: Lyrics core (timing math)

**Files:**
- Create: `services/lyricscore.js` (`.pragma library`, pure functions)
- Test: `tests/tst_lyricscore.qml`

**Interfaces:**
- `clockNow(a: {pos, rate, playing, receivedAt}, nowMs: number) -> number` seconds.
- `lineIndexAt(lines, t) -> int` last line with `line.t <= t`, −1 before the first (binary search).
- `lineEnd(lines, i) -> number` = `end ?? lines[i+1].t ?? lines[i].t + 5`.
- `wordProgress(w: {t, d}, t) -> number` in [0, 1].
- `view(lines, t) -> { current: int, next: int, gap: bool }`
  - `i = lineIndexAt`; `gap` is true when either
    - intro: `i = −1` and `lines[0].t ≥ 4` (the whole intro counts, so the dots don't vanish 4 s before the first line), or
    - between lines: `i ≥ 0`, `i + 1 < lines.length`, `t ≥ lineEnd(lines, i)` and `lines[i+1].t − lineEnd(lines, i) ≥ 4`.
  - When `gap`: `current = −1`, `next = i + 1` (or −1 past the end). Else `current = i`, `next = i + 1` (or −1). Before the first line without a gap: `current = −1`, `next = 0`.

- [ ] **Step 1: Write failing tests:** `test_clockPlaying` (pos 10, rate 1, +500 ms → 10.5), `test_clockPaused` (stays 10), `test_clockRate` (rate 1.25, +1000 ms → 11.25), `test_lineIndexBeforeFirst`, `test_lineIndexMiddle`, `test_lineIndexAfterLast`, `test_wordProgressClamps` (before 0, mid 0.5, after 1), `test_viewGapBetweenLines` (line ends 20, next at 30, t=25 → gap), `test_viewShortPauseNoGap` (next at 22 → no gap, current stays), `test_viewIntroGap`, `test_viewLastLine` (next −1).
- [ ] **Step 2:** `qmltestrunner -input tests/tst_lyricscore.qml` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Rerun → PASS.

---

### Task 4: Lyrics service, setting, IPC

**Files:**
- Create: `services/Lyrics.qml` (singleton, registered like the other `services/` singletons)
- Modify: `config/Config.qml` (add `property bool islandLyrics: true` under "Dynamic Island"), `modules/settings/PageIsland.qml` (new SRow after "Now playing": title "Lyrics", subtitle "Synced lyrics from Riff in the expanded player"), `shell.qml` IpcHandler (add `function lyrics(): string`)

**Interfaces:**
- Consumes: Task 1 script, Task 3 `lyricscore.js`, `Media.active`.
- Produces: `Lyrics.sheet` (object|null), `Lyrics.anchor` ({pos, rate, playing, receivedAt}), `Lyrics.available: bool`, `Lyrics.now(): real` (= `clockNow(anchor, Date.now())`). IPC `qs -c aqua ipc call aqua lyrics` returns `JSON.stringify({available, id: sheet?.id ?? null, lines: sheet?.lines.length ?? 0, now})`.
- Behavior: `Process` runs `python3 <shellPath>/services/lyrics-bridge.py`, `stdout: SplitParser`. `sheet` → set sheet; `sync` → set anchor only if `id === sheet?.id`; `clear` → null both. A 1 s `Timer` re-evaluates staleness (`Date.now() − anchor.receivedAt > 5000`). On process exit: restart after 2 s, doubling to max 60 s; reset back-off after 30 s of uptime.

- [ ] **Step 1:** Implement; restart the shell (Global Constraints procedure).
- [ ] **Step 2: Verify**:
  `curl -s -o /dev/null -w '%{http_code}' -H 'X-Aqua-Lyrics: 1' -d '{"type":"sheet","id":"x","title":"T","artist":"A","lines":[{"t":0,"end":null,"text":"hi","words":[]}]}' http://127.0.0.1:47380/` → `204`; then a `sync` for `"x"` → `204`; `qs -c aqua ipc call aqua lyrics` → `"available":true` only while MPRIS active is Riff (play something in Riff), else false. Wait 6 s with no sync → `"available":false`.
- [ ] **Step 3:** `qs log -c aqua` shows no new warnings from Lyrics.qml.

---

### Task 5: Island lyrics block + Inter

**Files:**
- Create: `modules/island/LyricsBlock.qml`
- Modify: `modules/island/Island.qml` (player sizes + anchors, lines ~33–39 and ~287–390)
- Install: Inter into `~/.local/share/fonts/Inter/` from the latest `rsms/inter` GitHub release (`InterVariable.ttf`, `InterVariable-Italic.ttf`); `fc-cache -f`.

**Interfaces:**
- Consumes: `Lyrics.*` (Task 4), `lyricscore.js` (Task 3), `Theme`.
- Produces: `LyricsBlock { active: bool }` with fixed `implicitHeight` (constant `blockH`, ~78 px: 2×22 current + 18 next + spacing); internal `FrameAnimation` running only when `active && Lyrics.anchor.playing`.

- [ ] **Step 1:** Install Inter; `fc-list | grep -i "Inter Variable"` (or `Inter`) → non-empty.
- [ ] **Step 2:** `LyricsBlock.qml`: holds `t` (updated each frame from `Lyrics.now()`), `v = view(lines, t)`. Current line: a `Flow` of word items. Each word = dim `Text` + white `Text` clipped by an `Item` whose width = `wordProgress × width` (left to right). Line-only: white when `t ≥ line.t`. Gap: three 6 px dots breathing (opacity 0.3↔1, 1.2 s, staggered). Next line: `Text`, `elide: Text.ElideRight`, `maximumLineCount: 1`. Font `"Inter"`, `Font.Bold` for current. Line change: outgoing item translates up by ~20 px and fades out; incoming next → current position via SpringValue (stiffness/damping like the pill, durations from `Theme.durSpring`). Classic mode (`Theme.classic`): no dim layer, fill shown as an underline bar under the active word.
- [ ] **Step 3:** `Island.qml`: `readonly property bool showLyrics: Lyrics.available && mode === "player"`; `sizes.player.h = 152 + (Lyrics.available ? blockH + 12 : 0)`; place `LyricsBlock` below `art` (topMargin 12) with `visible/opacity` tied to `Lyrics.available`; `prog.anchors.top` = lyrics block's bottom when available, else `art.bottom` (topMargin 10 unchanged).
- [ ] **Step 4: Verify visually** (restart shell; play a song with word-synced lyrics in Riff with the plugin installed or simulate via curl; `qs -c aqua ipc call aqua island` to expand; `grim -g "<island rect>"` burst of 3 shots 300 ms apart): lyrics block between art row and bar; words visibly filling across shots; no-lyrics song → player identical to a "before" screenshot taken first.

---

### Task 6: Install plugin and end-to-end check

**Files:**
- Copy `extras/riff-aqua-lyrics.js` → `~/.cache/devsize/plugins/aqua-lyrics.js`; add `"aqua-lyrics.js": true` to `~/.cache/devsize/plugins/plugins.json` `enabled` (keep existing keys).

- [ ] **Step 1:** Install; ask the user to restart Riff (it was started by them).
- [ ] **Step 2:** With a song playing: `qs -c aqua ipc call aqua lyrics` → available true, `lines` > 0. Expand island, grim burst → words fill in time with Riff's own lyric view (compare a Riff window shot at the same moment).
- [ ] **Step 3:** Seek in Riff, pause, change speed → screenshot shows matching state. Skip to a track without lyrics → block gone within ~1 s, player back to normal height.
- [ ] **Step 4:** Kill/restart the shell while playing → lyrics back within ~2 s.

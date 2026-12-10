# Lyrics in the Dynamic Island (via Riff)

Date: 2026-12-10 · Status: draft, awaiting approval

## Intent

Lyrics in the island has been one of the big ideas for Aqua. Riff already finds
lyrics and syncs them to the line and the word, so Aqua borrows Riff's lyrics
instead of building its own lyrics source. The island draws and animates them
itself, so they move like the rest of the shell, and the island becomes more
useful as a player.

## What the user sees

- **Collapsed island while music plays:** unchanged (album art + playing bars).
- **Expanded island (click), Riff playing, synced lyrics available:** the player
  grows taller and a lyrics block appears **between** the title/artist/art row
  and the progress bar + controls:

```
┌──────────────────────────────────────────┐
│ [art]  Don't Like.1                ▁▃▅▃  │  unchanged
│        Kanye West, Chief Keef…           │
│                                          │
│  Don't like, don't like, don't like      │  current line: bold Inter, each
│  That's that **** I don't like           │  word fills dim → white, left→right
│                                          │  next line: dimmed, below
│ 1:02 ━━━━━━○─────────────────── -3:41    │  unchanged
│            ⏮     ⏸     ⏭                 │  unchanged
└──────────────────────────────────────────┘
```

- When the current line ends, it slides up and away, and the next line moves
  into its place, using Aqua's own springs and timings (Theme.durSpring etc.).
- **No lyrics** (Riff found none), **unsynced lyrics only**, **player isn't
  Riff**, or **Riff/plugin not running:** the expanded player looks exactly like
  today, at today's size.

## Goals

- Word-level karaoke fill driven by Riff's word timings, smooth at display rate.
- Timing matches what Riff shows: Riff's audio clock, its per-track lyric
  offset and its playback speed.
- Animations consistent with the shell (springs, Theme durations, motion setting).

## Non-goals

- Lyrics in the collapsed island.
- Lyrics for other players (Firefox, Spotify…). Riff only.
- Aqua fetching lyrics itself, translations, romanization, editing offsets from Aqua.

## Anti-goals (a failure even if it "works")

- Fill that stutters, lags or drifts from the song.
- Island showing lyrics for the wrong song (stale sheet after a track change).
- Any new always-mapped window or noticeable idle CPU/memory cost (each mapped
  window costs ~80–100 MB on this machine).
- Something that breaks the island when Riff isn't installed or running.

## Constraints (found in code)

- Riff plugins are JS run in Riff's renderer (`new Function('Riff', 'plugin', …)`).
  They can read `window.state` (incl. `state.syncedLyrics`, `state.currentTrack`),
  get the `<audio>` element via `Riff.audio()`, and use `fetch` freely
  (`webSecurity: false`). Plugin events: `ready`, `play`, `pause`, `trackchange`;
  seek/rate come from the audio element's own events.
- `state.syncedLyrics` lines look like `{ time (s), end?, text, words?, isGap? }`.
  `words` items vary by provider: `{ word|text, start|startTimeMs|time|startTime, end? }`
  in seconds or ms (Riff normalizes them in `lyrics.js` ~L99–250). Lyrics load
  **asynchronously after** `trackchange` and can be **replaced** later (word-timed
  lyrics upgrading line-timed ones).
- Riff's lyric offset isn't exposed: it's `localStorage.riff_lyrics_offsets[key]`
  with key = `window.getTrackCanonicalId(track) || track.id || "artist:title"`,
  clamped to ±60 s. Riff adds +0.25 s look-ahead for custom lyrics only.
- Quickshell can't receive HTTP on its own (no WebSockets module installed;
  `Quickshell.Io` sockets are Unix-only, which a browser can't reach).
- Riff is on MPRIS as identity `"Riff"` while playing, so the existing expanded
  player (art, title, bar, controls) already works for it.
- Inter is not installed system-wide (Riff downloads it for itself).

## Approaches considered

1. **Push the lyric sheet once per track; the island keeps time and animates
   itself** (re-synced ~1/s and on play/pause/seek/rate). Smooth regardless of
   message timing, tiny traffic, animation owned by the shell. **Chosen** by the
   user: keeps animations consistent with the shell and makes the island more
   capable.
2. Plugin computes the current line/word and pushes every change; the island just
   draws. Simpler island, but every word depends on a message arriving on time:
   stutter on fast tracks, laggy fill.
3. Island keeps time from MPRIS position. No sync messages, but MPRIS position is
   coarse and doesn't include Riff's lyric offset: drift and early/late words.

## Design

### 1. Riff plugin: `aqua-lyrics.js`

Source kept at `aqua/extras/riff-aqua-lyrics.js`; installed into Riff's plugin
folder (`~/.cache/devsize/plugins/`) and enabled in `plugins.json`.

- Watches for the current lyric sheet: on `trackchange` and on a light poll
  (~500 ms) compares `state.syncedLyrics` by reference/fingerprint, so late and
  replaced lyrics are picked up.
- Normalizes lines into a compact sheet:
  `{ id, title, artist, lines: [{ t, end, text, words: [{ w, t, d }] }] }`
  with all times in seconds. Gap lines are dropped. Lines without word timing
  get `words: []` (line-synced). If no line has a valid start time (plain
  lyrics) or there are no lyrics, it sends `clear`.
- Sends a `sync` about every 1 s while a track is loaded (playing **or paused**,
  so paused lyrics stay on screen, frozen) and immediately on play, pause,
  `seeked`, `ratechange` and offset changes:
  `{ id, pos (audio.currentTime + offset), rate, playing }`.
- Sends `clear` on track change before the new sheet is ready.
- Transport: `POST http://127.0.0.1:47380/` with header `X-Aqua-Lyrics: 1` and a
  JSON body `{ type: "sheet" | "sync" | "clear", … }`. Errors are swallowed
  (shell not running = nothing happens). If the listener answers `409` to a
  `sync` (it doesn't know that sheet id, e.g. the shell restarted), the plugin
  re-sends the sheet.
- `stop()` sends `clear` and removes all listeners and timers.

### 2. Listener: `aqua/services/lyrics-bridge.py`

- Tiny Python stdlib HTTP server bound to `127.0.0.1:47380`, started and owned by
  the shell (Quickshell `Process`), dies with it.
- Accepts only `POST /` with the `X-Aqua-Lyrics: 1` header and body ≤ 256 KB.
  It never answers CORS preflights, so ordinary web pages in Firefox can't send
  it anything (they'd need a preflight for the custom header). Riff can, because
  it has web security off.
- Remembers the last sheet id; replies `409` to a `sync` for an unknown id.
- Writes each accepted message as one JSON line on stdout.

### 3. Shell service: `aqua/services/Lyrics.qml` (singleton)

- Runs the bridge process; parses its stdout lines (`SplitParser`).
- Holds `sheet`, and the clock anchor `{ pos, rate, playing, receivedAt }`.
- `available`: a sheet is present, `Media.active?.identity === "Riff"`, the
  island lyrics setting is on, and a sync arrived in the last ~5 s.
- `now()`: `pos + (playing ? (Date.now() - receivedAt) / 1000 * rate : 0)`.
- Restarts the bridge if it exits (back-off, so a port clash can't loop hot).

### 4. Island: `modules/island/Island.qml` (+ a new `Lyrics` component)

- `sizes.player.h` grows by the lyrics block height **only when**
  `Lyrics.available`; the pill's existing springs animate the change.
- The lyrics block sits between the art row and `prog`; `prog` is anchored below
  it when present, below `art` otherwise. Everything else is unchanged.
- Block: fixed height, so the island doesn't jump between lines: current line
  (up to 2 wrapped lines) + next line (1 line, elided). The current line is bold
  Inter ~17 px. Each word is drawn dim (Theme.textFaint) with a white copy on
  top, clipped to the word's fill progress (`(now − t) / d`, clamped). The next
  line is Theme.textDim, ~15 px.
- Line-synced lines (no word timings): the whole line turns white at its start.
- Instrumental gaps (≥ 4 s with no line): three dots that breathe, like Riff's
  gap indicator.
- Before the first line: the first line shows as "next".
- Line change: the outgoing line moves up and fades, the next line moves up and
  becomes current, with springs scaled by the motion setting (Theme.durSpring).
- The frame-driven clock (`FrameAnimation`) runs **only** while the player is
  expanded, lyrics are available and Riff is playing: zero cost otherwise.

### 5. Settings

- `PageIsland.qml`: new row "Lyrics", "Synced lyrics from Riff in the expanded
  player", default on (`o.islandLyrics`, added to `Config.qml`).

### 6. Font

- Install Inter (variable, from the official rsms/inter release) into
  `~/.local/share/fonts` and refresh the cache; no sudo needed.

## Calls I made (check these)

- Paused: lyrics stay visible, frozen on the current word.
- Lyrics only for Riff, matched by MPRIS identity `"Riff"` plus a fresh sync.
- Unsynced (plain) lyrics show nothing, since they can't be synced.
- Line-synced lyrics light up a whole line at once instead of faking word timing.
- Fixed-height lyrics block (2 lines current + 1 next) so the island stays still.
- Port 47380, custom-header check instead of a shared secret (the plugin can't
  read files, and Firefox pages can't pass the preflight).
- New "Lyrics" toggle in Island settings, on by default.
- Inter installed per-user rather than via pacman.

## Left to the builder

- Exact font sizes, spacing and spring constants within the above, tuned against
  real songs.
- Port-clash handling details and log wording.
- Classic Mac (1-bit) mode: keep the fill readable (e.g. underline-style
  progress instead of dim → white) if dim text dithers badly.

# Lock & Login Customization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One customizable, heavily animated face shared by Aqua's lock screen and the greetd login screen, configured from Settings → Lock & Login and synced to the login screen without sudo.

**Architecture:** A self-contained QML module `modules/lock/face/` (no `qs.*` imports) takes a normalized `style` object and a precomputed `motion` table as plain data. The lock host (`LockContent.qml`) feeds it from Config/Theme/services and does PAM; the greeter host (`greeter/shell.qml`) feeds it from `/var/lib/aqua-greeter/current/style.json` and does greetd. `GreeterSync` copies face code + style + wallpaper + weather into a generation folder and flips a `current` symlink atomically; the greeter falls back to `/etc/greetd/aqua/face/` if the synced face fails to load.

**Tech Stack:** Quickshell (Qt 6.12, QML), QtMultimedia, Quickshell `ColorQuantizer`, GLSL → `.qsb` via `/usr/lib/qt6/bin/qsb --qt6`, POSIX sh, Python unittest, Open-Meteo HTTP via `curl`.

**Spec:** `docs/specs/2026-12-18-lock-login-customization-design.md`

## Global Constraints

- Nothing under `modules/lock/face/` may import `qs.*` or use relative paths that leave `face/` (it is copied as-is to `/var/lib/aqua-greeter/<gen>/face/` and `/etc/greetd/aqua/face/`).
- Defaults reproduce today's look: Frosted, Centered, dots, shake, zoom-out handoff, white clock, Adwaita Sans, blur 1.0, brightness −0.08, saturation 0.2, same wallpaper for login.
- Weather: Open-Meteo only (`api.open-meteo.com/v1/forecast`, `geocoding-api.open-meteo.com/v1/search`); requests carry only coordinates / the city name; off until a city is set; refresh every 30 min.
- Shared folder: `/var/lib/aqua-greeter`, owned by myth, mode 755; files 644, dirs 755; layout `gen-<n>/{face/,style.json,wallpaper.<ext>,weather.json}` + symlink `current -> gen-<n>`.
- Video/shader backgrounds and animated weather icons stop when their surface is not visible (NVIDIA: ~80–100 MB per mapped surface; never add a new surface for previews).
- Lock stays inside `WlSessionLock`. Lock preview (`Ui.lockPreview`) keeps working.
- Tests: `QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/<file>.qml`; Python: `python3 -m unittest tests/<file>.py`.
- Restart Aqua for live checks: SIGKILL every PID from `qs list --all`, then `setsid -f qs -c aqua >/dev/null 2>&1 </dev/null`. Never `pkill -f`.
- Commit and push every task (repo rule); commit trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

### The `style` object (produced by `face/style.js normalize()`, consumed everywhere)

```
{
  clock:   { font: "Adwaita Sans", weight: 700, scale: 1.0 (0.6–1.6), color: "white" | "accent" | "wallpaper" | "#rrggbb",
             h24: true, stacked: false, date: true, dateFormat: "dddd, d MMMM", offset: 0 (−200…200 px) },
  surface: "frosted" | "glass" | "solid", radius: 17 (0–24), borderWidth: 1 (0–2), borderOpacity: 0.18 (0–1), grain: false,
  accentFrom: "custom" | "wallpaper", accent: "#0a84ff",
  background: "image" | "video" | "shader", shader: "drift" | "caustics",
  idleBlur: 1.0 (0–1), typingBlur: 1.0 (0–1), dim: 0.08 (0–0.6), scrim: "off" | "radial" | "bottom",
  layout: "centered" | "bottomLeft" | "split",
  widgets: { clock: true, weather: false, media: true, status: true, greeting: false, power: true },
  greeting: "" (empty = automatic "Good morning/afternoon/evening, <user>"), powerShow: "always" | "hover",
  password: "dots" | "underline" | "pill" | "pulse", error: "shake" | "flash" | "text", handoff: "zoom" | "curtain" | "dissolve" | "fade",
  loginIdleSec: 20 (0 = never),
  weather: { unit: "c" | "f", hourly: false }
}
```

Stored as `Config.o.lockStyle` (`property var lockStyle: ({})`, raw, partial); always read through `normalize()`. Top-level Config keys: `loginSameWallpaper: true`, `loginWallpaper: ""`, `weatherCity: ""`, `weatherLat: 0`, `weatherLon: 0`.

### The `motion` table (produced by `face/style.js motionTable(m)`)

`{ <role>: { duration: int ms, type: int (Qt Easing enum), curve: [..], overshoot: real } }` for every role in `["open","close","fade","fadeOut","move","resize","press","tint","page"]`, computed from `Theme.m` with the role's own default `ms`.

## Review Focus

- A `settings.json` from before this change (no `lockStyle`, or one with unknown/garbage values) must give today's look, not a crash or blank screen. → Task 1 `test_garbageFallsBackToDefaults`.
- A broken synced face (syntax error in `current/face/Face.qml`) must still give a working login screen. → Task 12 `test_brokenFaceFallsBack` (greeter loader check) + live check.
- Wallpaper path that is missing, unreadable or not an image/video: lock and login show the Aqua gradient; sync skips the file. → Task 12 `test_skipsNonMedia`, Task 3 `test_missingWallpaperShowsGradient`.
- No network at boot / Open-Meteo down: weather widget shows the cached forecast with its age, or hides; the login screen never waits on it. → Task 9 `test_staleCacheStillShown`, `test_noCacheHides`.
- Typing fast while authenticating, or pressing Enter twice: one auth attempt, no lost characters after a failure clears the field. → Task 7 `test_doubleSubmitIgnored`.

---

### Task 1: Style defaults and normalization

**Files:**
- Create: `modules/lock/face/style.js`
- Modify: `config/Config.qml` (add `lockStyle`, `loginSameWallpaper`, `loginWallpaper`, `weatherCity`, `weatherLat`, `weatherLon` next to the Lock screen keys)
- Test: `tests/tst_lockstyle.qml`

**Interfaces:**
- Produces: `.pragma library` `style.js` with `DEFAULTS` (the object above), `normalize(raw) -> style` (deep-merges onto DEFAULTS; drops unknown enum values, clamps numbers to the ranges above, rejects non-`#rrggbb` hex), `set(raw, path, value) -> newRaw` (copy with `"clock.font"`-style dotted path replaced; used by Settings so JsonAdapter sees a new object).

- [ ] **Step 1: Write failing tests** in `tests/tst_lockstyle.qml`:
  - `test_emptyIsDefaults`: `normalize({})` deep-equals `DEFAULTS`; `normalize(undefined)` too.
  - `test_partialMerges`: `normalize({ clock: { stacked: true } }).clock` → `stacked === true`, `font === "Adwaita Sans"`.
  - `test_garbageFallsBackToDefaults`: `{ surface: "neon", clock: { scale: 9, color: "#zzz" }, radius: -5, widgets: "x" }` → `surface "frosted"`, `scale 1.6`, `color "white"`, `radius 0`, `widgets` = defaults.
  - `test_setReturnsCopy`: `set(raw, "clock.offset", 40)` returns a new object with `clock.offset 40`; `raw` unchanged.
- [ ] **Step 2: Run** `... qmltestrunner -input tests/tst_lockstyle.qml` → FAIL (style.js missing).
- [ ] **Step 3: Implement** `style.js` and the Config keys.
- [ ] **Step 4: Run** → all pass.
- [ ] **Step 5: Commit + push** `feat(lock): style defaults and normalization`.

### Task 2: Motion table and FaceAnim

**Files:**
- Modify: `modules/lock/face/style.js` (add `motionTable`, `easingType`)
- Create: `modules/lock/face/FaceAnim.qml`
- Test: `tests/tst_lockstyle.qml`

**Interfaces:**
- Consumes: `Theme.m` shape from `services/motion.js resolve()` (`{kind, easing, curve, overshoot, ms, …}` per role); `M.siteDuration(r, NaN, true)` for the duration (compute in the host, pass in: `motionTable(m, durationFn)`).
- Produces: `motionTable(m, durationFn) -> table` (shape above; `type` = `Easing.BezierSpline` (value from QML passed via `easingType`) unless `kind === "qt"`); `easingType(name) -> int` mirroring `Theme.easing()`. `FaceAnim.qml`: `NumberAnimation` with `property var motion`, `property string role: "open"`, `property real mult: 1` (duration multiplier for per-site timing), `property var custom: null` (`{duration, curve}`).
- [ ] **Step 1: Tests:** `test_motionTableHasAllRoles` (9 roles, integer durations > 0 using `M.resolve("hyperos-4",{speed:1})` and `M.siteDuration`); `test_qtRoleKeepsEasing` (a `kind: "qt"` role with `easing: "OutBack"` → `type === Easing.OutBack`); `test_faceAnimPlays` (FaceAnim on an Item property reaches target within `duration + 200` ms).
- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** **Step 4: Run** → pass. **Step 5: Commit + push** `feat(lock): motion table for the shared face`.

### Task 3: Face extraction (today's look) + lock host

**Files:**
- Create: `modules/lock/face/Face.qml`, `face/FaceBackground.qml`, `face/Surface.qml`, `face/MediaCard.qml`, `face/qmldir` not needed (directory import)
- Modify: `modules/lock/LockContent.qml` (becomes host), `modules/lock/Lock.qml` (unchanged API)
- Create: `services/LockStyle.qml` (singleton: `readonly property var style: S.normalize(Config.o.lockStyle)`, `readonly property var motion: S.motionTable(Theme.m, …)`, `function set(path, v)`)
- Test: `tests/tst_face.qml`

**Interfaces:**
- Consumes: Task 1 `normalize`, Task 2 `motionTable`/FaceAnim.
- Produces: `Face.qml` — properties `style`, `motion`, `user: string`, `mode: "lock"|"login"`, `preview: bool`, `wallpaperSource: url`, `weather: var` (null ok), `media: var` (null ok; `{title, artist, artUrl, playing, lyricsItem: Item|null, previous(), toggle(), next()}`), `sessions: var` (`[{name, command: [..]}]`), `sessionIndex: int`; signals `submitted(string password)`, `powerAction(string name)` (`"suspend"|"reboot"|"poweroff"`), `sessionChosen(int index)`, `finished()`; functions `fail(string message)`, `setBusy(bool)`, `succeed()` (plays handoff then emits `finished`); `readonly property bool typing` (field non-empty or focused within the last 5 s). Face itself never authenticates. MediaCard lyric block is supplied by the lock host as an `Item` (keeps `LyricsBlock` and its qs deps outside face/).
- [ ] **Step 1: Tests** (`tests/tst_face.qml`, Face with `DEFAULTS` style, a motion table, no wallpaper): `test_enterEmitsSubmitted` (type "abc" via `keyClick`s, Return → `submitted("abc")` once); `test_failClearsAndShowsMessage` (`fail("Incorrect password")` → field empty, error label text matches); `test_missingWallpaperShowsGradient` (`wallpaperSource: "file:///nonexistent.jpg"` → gradient item visible); `test_succeedEmitsFinished` (`succeed()` → `finished` within 2 s).
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** Face with today's layout (port of current `LockContent.qml` visuals, `RoleAnim` → `FaceAnim`, `Label`/`Icon`/`CircleButton` → face-local Text/Icon items). LockContent becomes: `Face { style: LockStyle.style; motion: LockStyle.motion; user; mode: "lock"; wallpaperSource from Wall.path; media from Media.active + LyricsBlock; onSubmitted → PamContext; onFinished → unlocked() }`.
- [ ] **Step 4: Run tests** → pass. **Live check:** `qs -c aqua ipc call aqua lockPreview`, grim screenshot, compare against the 2026-12-17 look (same clock, pill, media card); password via preview still closes it.
- [ ] **Step 5: Commit + push** `refactor(lock): shared face module, lock host`.

### Task 4: Clock customization + odometer digits

**Files:** Create `face/FaceClock.qml`, `face/RollDigit.qml`; modify `Face.qml`. Test: `tests/tst_face.qml`.

**Interfaces:** Produces `FaceClock { style; motion; date: Date; accentColor: color; wallpaperColor: color }`. Colors: `"white"` → `rgba(1,1,1,0.9)`, `"accent"` → accentColor, `"wallpaper"` → wallpaperColor lightened to ≥ 0.75 lightness, hex as-is. `stacked` = hours over minutes, line spacing −0.12 em. 12h hides AM/PM (iOS). Each digit is a `RollDigit` that rolls vertically (old out up, new in from below, `move` role) when it changes. `offset` shifts the clock block vertically, animated with `move`.
- [ ] **Step 1: Tests:** `test_clock12h` (date 15:07, `h24:false` → text "3:07"); `test_clockStacked` (two rows "15" and "07"); `test_clockColorHex` (`"#ff0000"` → digit color red); `test_digitRolls` (change minute → RollDigit `rolling` true, then false after the animation).
- [ ] **Step 2–4:** fail → implement → pass; live check: screenshots with stacked + 12h + scale 1.4 + offset 120.
- [ ] **Step 5: Commit + push** `feat(lock): customizable clock with rolling digits`.

### Task 5: Surfaces, accent, corners, grain

**Files:** Modify `face/Surface.qml`; create `face/shaders/grain.frag` + `.qsb`; modify `Face.qml`. Test: `tests/tst_face.qml`.

**Interfaces:** `Surface { style; accent: color; blurSource: Item }` — frosted: `MultiEffect` blur of `blurSource` clipped to the rounded rect, blurMax 48, white tint 0.12; glass: blurMax 16, tint 0.06, hairline border `borderWidth`/`borderOpacity` + 1 px inner highlight on top edge; solid: `rgba(0.11,0.11,0.12,0.92)`, no blur. Grain: ShaderEffect overlay (static seed, 0.04 strength), only when `style.grain`. Accent: `style.accentFrom === "wallpaper"` → Quickshell `ColorQuantizer { source: wallpaperSource; depth: 3; rescaleSize: 64 }`, pick the most saturated color with lightness 0.35–0.75, fallback `style.accent`. Face exposes `readonly property color accentColor`.
- [ ] **Step 1: Tests:** `test_solidHasNoBlur` (Surface solid → no `MultiEffect` child enabled); `test_accentFallback` (accentFrom wallpaper with no wallpaper → `accentColor === style.accent`); `test_radiusApplied` (radius 0 → password pill radius 0; radius 24 → min(24, height/2)).
- [ ] **Step 2–4:** fail → implement (compile shader: `/usr/lib/qt6/bin/qsb --qt6 -o face/shaders/grain.frag.qsb face/shaders/grain.frag`) → pass; live screenshots of all three surfaces + grain.
- [ ] **Step 5: Commit + push** `feat(lock): surface presets, wallpaper accent, grain`.

### Task 6: Background: image / video / shader, idle↔typing blur, dim, scrim

**Files:** Modify `face/FaceBackground.qml`; create `face/shaders/drift.frag`, `face/shaders/caustics.frag` (+ `.qsb`). Test: `tests/tst_face.qml`.

**Interfaces:** `FaceBackground { style; source: url; typing: bool; active: bool }`. Video: `MediaPlayer { loops: MediaPlayer.Infinite; audioOutput: null }` + `VideoOutput`, `playing` only while `active`; video chosen when `style.background === "video"` and source ends in `.mp4|.webm|.mkv|.mov`, else image. Shader: `ShaderEffect` with `time` uniform driven by a `FrameAnimation` running only while `active`. Blur animates between `idleBlur` and `typingBlur` with the `fade` role (ms 400) when `typing` changes. Dim = brightness −`dim`. Scrim: radial = radial gradient centred on the auth area, 0.45 alpha edge; bottom = linear 0 → 0.45 over the lower 45%.
- [ ] **Step 1: Tests:** `test_blurFollowsTyping` (idle 0, typing 1: set `typing` true → effect blur reaches 1); `test_videoPausedWhenInactive` (`active:false` → player not playing); `test_scrimModes` (each mode toggles the matching item's visibility).
- [ ] **Step 2–4:** fail → implement → pass; live check with a short local `.mp4` and both shaders; `nvidia-smi` memory before/after preview closes (shader/video freed).
- [ ] **Step 5: Commit + push** `feat(lock): video and shader backgrounds, typing blur, scrim`.

### Task 7: Password field styles, error feedback, busy morph

**Files:** Create `face/PasswordField.qml`; modify `Face.qml`. Test: `tests/tst_face.qml`.

**Interfaces:** `PasswordField { style; motion; accent: color; busy: bool; signal submitted(string text); function fail(string msg); readonly property string text }`. Styles: dots = one 8 px dot per char, each pops in (`press` role, scale 0→1.2→1); underline = bar under the field grows with length (`move`); pill = pill width grows from 230 by 6 px per char up to 330 (`resize`); pulse = accent ring flashes 0.6→0 on each key (`fade`). Errors: shake (existing keyframes), flash (ring + message go `#ff453a` then back over 600 ms, `tint`), text (message only). Busy: content fades, pill shrinks to a 34 px circle with a spinning arc (`resize`); reverses on `fail`.
- [ ] **Step 1: Tests:** `test_dotsCountMatches` (type 5 chars → 5 dot items); `test_doubleSubmitIgnored` (Return twice while `busy` → one `submitted`); `test_failKeepsTypingAfter` (`fail()`, then type "x" → `text === "x"`); `test_errorFlashColor` (error "flash" → ring color animates to `#ff453a`).
- [ ] **Step 2–4:** fail → implement → pass; grim frame bursts (`for i in $(seq 8); do grim ...; sleep 0.05; done`) of each style + each error.
- [ ] **Step 5: Commit + push** `feat(lock): password field styles and feedback`.

### Task 8: Layouts, widgets (status, greeting, power, sessions)

**Files:** Create `face/StatusRow.qml`, `face/Greeting.qml`, `face/PowerBar.qml`, `face/SessionPicker.qml`, `face/sessions.js`; modify `Face.qml`. Test: `tests/tst_face.qml`, `tests/tst_lockstyle.qml`.

**Interfaces:**
- Layouts as `states` on Face (`centered`, `bottomLeft`, `split`) changing anchors; `transitions` use `AnchorAnimation` with the `move` role.
- `StatusRow { network: string ("wifi"|"ethernet"|"offline"); layout: string (keyboard layout short name); capsLock: bool }` — host supplies data (lock: Network service + `hyprctl devices -j` caps/layout; greeter: `nmcli -t -f TYPE,STATE dev` once + the same hyprctl call). Caps Lock pill animates in/out (`open`/`close`).
- `Greeting { text: string; user: string; date: Date }`: empty text → "Good morning" (5–12) / "Good afternoon" (12–18) / "Good evening" (otherwise) + ", " + user.
- `PowerBar { showMode: "always"|"hover"; signal action(string name) }` — hover mode: hidden until the mouse is in the bottom 120 px or Tab focuses it; buttons spring on press.
- `SessionPicker` (login mode only): pill showing current session name; click opens a small list (`open` role), Up/Down/Enter keys.
- `sessions.js`: `parseDesktop(text) -> {name, command: [..]} | null` (reads `Name=` and `Exec=` from `[Desktop Entry]`, splits Exec on spaces, drops `%` field codes, null if `NoDisplay=true` or no Exec); `withTty(list) -> list + {name: "TTY (shell)", command: ["fish", "-l"]}`.
- [ ] **Step 1: Tests:** `test_parseDesktop` (Hyprland file text → `{name:"Hyprland", command:["start-hyprland"]}`); `test_parseNoDisplay` → null; `test_greetingByHour` (09:00 → "Good morning, myth"); `test_layoutSplit` (layout split → clock x < width/2, auth x > width/2); `test_powerHoverHidden` (hover mode → bar opacity 0 until `hovered` true).
- [ ] **Step 2–4:** fail → implement → pass; screenshots of all three layouts with all widgets on.
- [ ] **Step 5: Commit + push** `feat(lock): layouts, status, greeting, power and session widgets`.

### Task 9: Weather service + widget

**Files:** Create `face/weather.js`, `face/WeatherWidget.qml`, `services/Weather.qml`. Test: `tests/tst_weather.qml`.

**Interfaces:**
- `weather.js`: `forecastUrl(lat, lon, unit) -> string` (`current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min&hourly=temperature_2m,weather_code&forecast_hours=4&timezone=auto&temperature_unit=celsius|fahrenheit`); `geocodeUrl(city)`; `parseForecast(json, now) -> {temp, code, isDay, high, low, hourly: [{hour, temp, code}], fetched: now}`; `parseGeocode(json) -> {name, lat, lon} | null`; `iconFor(code, isDay) -> {icon: <Material Symbols name>, anim: "sun"|"cloud"|"rain"|"snow"|"storm"|"fog"}` using WMO groups 0 / 1–3 / 45,48 / 51–67,80–82 / 71–77,85,86 / 95–99; `ageText(fetched, now) -> ""` under 1 h else `"2 h ago"`.
- `services/Weather.qml` singleton: geocode on `weatherCity` change (writes lat/lon to Config), fetch every 30 min via `curl -fsS --max-time 15`, `property var current` (parsed), writes `~/.cache/aqua/weather.json`.
- `WeatherWidget { weather; unit; hourly: bool; active: bool }`: temp, icon, high/low, optional hourly strip; icon idle animation per `anim` only while `active`; shows `ageText` when stale; hidden when `weather` is null.
- [ ] **Step 1: Tests** (`tests/tst_weather.qml`, fixtures in `tests/fixtures/openmeteo-forecast.json`, `openmeteo-geocode.json` saved from real responses): `test_parseForecast`, `test_parseGeocode`, `test_parseGeocodeEmpty` → null, `test_iconGroups` (0 day → sun, 61 → rain, 95 → storm, 73 → snow), `test_staleCacheStillShown` (fetched 3 h ago → widget visible, age "3 h ago"), `test_noCacheHides`.
- [ ] **Step 2–4:** fail → implement → pass; live: set city "Berlin" in Config, check `~/.cache/aqua/weather.json` and lock preview.
- [ ] **Step 5: Commit + push** `feat(lock): Open-Meteo weather widget`.

### Task 10: Motion — intro choreography, handoffs, login idle

**Files:** Modify `Face.qml`; create `face/shaders/dissolve.frag` (+ `.qsb`). Test: `tests/tst_face.qml`.

**Interfaces:** `Face.playIntro()` (called on completion and on wake): wallpaper from black + scale 1.04→1 (`open`, mult 1.4); clock drops 24 px + fades (`open`, delay 60 ms); widgets cascade 40 ms apart; auth area rises 30 px last. Handoffs (`succeed()`): zoom = content scale 1→1.08 + fade, wallpaper blur → 0; curtain = whole face `y` → −height (`close`, mult 1.3) with slight scale 0.98; dissolve = radial shader mask grows from the password field centre to the far corner (`close`, mult 1.5); fade = opacity only. `finished()` fires after the handoff ends. Login idle (`mode === "login"`, `style.loginIdleSec > 0`): after that many seconds without input, everything but the clock fades to 0 and the clock eases to the centre; any key/mouse → `playIntro()` (auth area only) and keep the typed key. Reduce-motion: when the motion table's `open.duration` is 0 or the Aqua style is "reduce", everything uses `fade`.
- [ ] **Step 1: Tests:** `test_each handoff emits finished` (loop the 4 modes, `succeed()` → `finished` within 2.5 s); `test_loginIdleDims` (loginIdleSec 1 → after 1.5 s auth opacity 0; `keyClick("a")` → auth visible and field text "a"); `test_lockModeNeverIdles`.
- [ ] **Step 2–4:** fail → implement → pass; grim frame bursts of intro and each handoff in lock preview; judge smoothness on screen with myth.
- [ ] **Step 5: Commit + push** `feat(lock): intro choreography, handoff transitions, login idle`.

### Task 11: Settings → Lock & Login

**Files:** Modify `modules/settings/PageLock.qml`, `modules/settings/SettingsWindow.qml` (title "Lock & Login", search keys: lock, login, clock, weather, greeter); create `modules/settings/LockPreview.qml`. Test: live.

**Interfaces:** Consumes `LockStyle.set(path, v)`, Weather, GreeterSync (`status` from Task 12; show "Not set up" until then). Groups and rows:
- Preview (top): `LockPreview` = a `Face` at 0.32 scale inside a rounded frame in the Settings window (no new surface), mode switch Lock | Login (`SSegmented`), "Replay" button (calls `playIntro`/handoff), and a handoff test button.
- Clock: font (`SSegmented`-style list of installed families from `Qt.fontFamilies()` filtered to: Adwaita Sans, Inter Variable, SF-like fallbacks found, plus any family containing "Display"/"Serif"/"Mono" — max 8), weight (Regular/Semibold/Bold/Heavy), size slider 60–160 %, color (White / Accent / Wallpaper / Custom + `STextField` hex), 24-hour, stacked, show date, offset slider −200…200.
- Style: surface (Frosted/Glass/Solid), accent (From wallpaper / Custom + hex), corner radius 0–24, border 0–2, border opacity, grain.
- Background: type (Image/Video/Shader), shader (Drift/Caustics), idle blur, typing blur, dim, scrim (Off/Radial/Bottom).
- Layout & Widgets: layout (Centered/Bottom-left/Split), toggles for weather, media, status, greeting (+ custom text field), power (Always/On hover).
- Motion: password (Dots/Underline/Pill/Pulse), error (Shake/Flash/Text), unlock (Zoom/Curtain/Dissolve/Fade), login idle seconds 0–60.
- Weather: city field (geocodes on Enter, shows resolved name), °C/°F, hourly strip.
- Login Screen: "Same wallpaper as lock screen" toggle; when off, picker (reuse `WallThumb` grid from `PageWallpaper.qml` + "Choose file…" accepting images and videos); sync status line; "Preview login screen" button (`Ui.lockPreview` with mode login).
- Keep the existing auto-lock / before-sleep / show-media rows and the Test group.
- [ ] **Step 1:** Build the page; each control writes through `LockStyle.set`.
- [ ] **Step 2: Live check:** open Settings → Lock & Login, change every control once, confirm the mini preview and `qs -c aqua ipc call aqua lockPreview` both update; `settings.json` contains `lockStyle` with only changed keys. Check `nvidia-smi` memory with Settings open vs. before (preview must not add a surface).
- [ ] **Step 3: Commit + push** `feat(settings): Lock & Login page with live preview`.

### Task 12: Greeter sync, greeter host, installer

**Files:**
- Create: `services/greeter-sync.sh`, `services/GreeterSync.qml`
- Modify: `greeter/shell.qml` (thin host), `greeter/install.sh`, `greeter/hyprland.lua` (unchanged unless the qs path changes)
- Test: `tests/test_greeter_sync.py`, `tests/tst_greeterhost.qml`

**Interfaces:**
- `greeter-sync.sh DEST FACE_DIR STYLE_JSON WALLPAPER WEATHER_JSON` (WALLPAPER/WEATHER may be ""): creates `DEST/gen-<epoch-ms>/` with `face/` (copy), `style.json`, `wallpaper.<ext>` only if `file --mime-type` is `image/*` or `video/*`, `weather.json` if given; chmod 644/755; `ln -sfn gen-X DEST/current.tmp && mv -T DEST/current.tmp DEST/current`; deletes all other `gen-*` except the new one and the previous one; exit 0 / non-zero with message on stderr. Exits 3 if DEST missing or not writable.
- `GreeterSync` singleton: `readonly property string status` (`"synced"`, `"syncing"`, `"not-set-up"`, `"error: …"`), runs the script 1 s after any change to `LockStyle.style`, `LockStyle.motion`, login wallpaper choice, `Weather.current`, or on start; `style.json` = `{ style, motion, user, loginWallpaper: "wallpaper.<ext>"|"" }` written to `$XDG_RUNTIME_DIR/aqua-greeter-style.json` first. Face code changes are picked up on Aqua restart (the sync runs on start).
- Greeter host: reads `/var/lib/aqua-greeter/current/style.json` (FileView); `Loader` source `file:///var/lib/aqua-greeter/current/face/Face.qml`, on `Loader.Error` or missing → `file:///etc/greetd/aqua/face/Face.qml` with `normalize({})` style and a built-in motion table (`fallback-motion.json` copied by the installer from a `motionTable` dump). Wires `submitted` → greetd createSession/respond, `finished` → `Greetd.launch(session.command, [], true)`, `powerAction` → `systemctl`, sessions from `/usr/share/wayland-sessions/*.desktop` via `sessions.js` (+ TTY). Weather: uses `weather.json`; if older than 30 min and `nmcli -t -f STATE general` says connected, fetches once in the background (same `weather.js` URLs, coordinates from style.json).
- Installer adds: `install -d -m 755 -o "$user" -g "$user" /var/lib/aqua-greeter`; copies `modules/lock/face/` to `/etc/greetd/aqua/face/` and a fallback motion dump; keeps the read-wallpaper-as-user step for the fallback wallpaper.
- [ ] **Step 1: Tests:** Python `test_greeter_sync.py` (temp dirs): `test_creates_generation_and_symlink`, `test_flip_is_atomic_symlink` (`current` is a symlink to an existing gen after each run), `test_keeps_only_two_generations` (3 runs → 2 gens), `test_skipsNonMedia` (a `.txt` as wallpaper → no wallpaper file, exit 0), `test_missing_dest_exits_3`. QML `tst_greeterhost.qml`: `test_brokenFaceFallsBack` (point the loader's primary path at a fixture `Face.qml` with a syntax error → loaded item comes from the fallback path).
- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** **Step 4: Run** → pass; `sh -n` on both scripts; `Hyprland --verify-config --config greeter/hyprland.lua`.
- [ ] **Step 5: Live:** myth runs `sudo sh ~/.config/quickshell/aqua/greeter/install.sh`; restart Aqua; Settings shows "synced"; `ls -l /var/lib/aqua-greeter/current/`; greeter preview `AQUA_GREETER_PREVIEW=1 qs -p greeter/shell.qml` reading the real shared folder; then myth reboots and logs in (only myth can verify greetd).
- [ ] **Step 6: Commit + push** `feat(greeter): synced shared face with fallback`.

### Task 13: Docs and wrap-up

**Files:** Modify `README.md` (Lock & Login section, Tests list, `shaders/` line), `docs/specs/2026-12-18-lock-login-customization-design.md` (mark "as built" deviations: `lockStyle` object instead of flat keys; style.json path `current/`).
- [ ] **Step 1:** Run every test file touched by this plan; all pass.
- [ ] **Step 2: Commit + push** `docs: lock & login customization`.

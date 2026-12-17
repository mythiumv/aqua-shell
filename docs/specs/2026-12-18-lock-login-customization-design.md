# Lock & Login customization — design

## Intent

myth wants the Aqua lock screen (Super+L) and the greetd login screen (`greeter/`, shipped 2026-12-17) to be **one design**, customizable the way iOS / macOS lock screens are: clock font, color and position, widgets (including weather), surface style, background, layout, and above all **animation**. A toggle gives the login screen its own wallpaper. Customization happens in Aqua's System Settings with a live preview.

Today the two screens are separate copies: `modules/lock/LockContent.qml` (uses qs.* singletons) and `greeter/shell.qml` (standalone, because the `greeter` user can't read `/home/myth`, mode 700).

## Goals

1. One shared face, used by the lock screen and the login screen; changes in Settings reach both without sudo.
2. Customization (all live, all in Settings → **Lock & Login**):
   - **Clock**: font (a short curated list of installed families + "Aqua font"), weight, size scale, color (white / accent / wallpaper color / custom hex), 12h/24h, stacked (`23` over `57`, iOS 16+ style) or inline, date on/off and date format.
   - **Surface style** for the cards (password pill, widgets, media, power): Frosted (heavy blur behind, low opacity), Glass (light blur, crisp hairline border), Solid (opaque, no blur/shader cost).
   - **Accent**: from wallpaper (Quickshell `ColorQuantizer`) or a custom hex; drives the password focus ring/glow, active icons, clock if "accent" chosen.
   - **Corners & borders**: radius 0–24 px, border width 0–2 px, border opacity.
   - **Grain**: optional film-grain overlay on translucent surfaces (shader, static seed).
   - **Background**: image, looping video (muted), or shader (Aqua gradient drift / caustics). Login wallpaper: "Same as lock screen" toggle; off → pick a separate image/video.
   - **Idle → typing blur**: idle blur, typing blur, dim amount; the wallpaper sharpens when idle and blurs as you start typing.
   - **Scrim**: off / radial vignette / bottom gradient, behind the auth area.
   - **Layout**: Centered, Bottom-left (editorial), Split (clock + widgets left, auth right), plus a **clock offset** slider (moves the clock block up/down within its layout; no free dragging — myth's call).
   - **Widgets** (each on/off): clock & date, weather, media (lock only, existing), status (network icon, keyboard layout, Caps Lock pill), greeting (`Good evening, myth` / custom text / off), power & session bar (always / on hover or Tab).
   - **Weather**: Open-Meteo (free, no key, no account). City set in Settings (geocoded once via Open-Meteo's geocoding API), °C/°F. Current temp + condition icon + high/low; optional 4-hour mini strip.
3. **Motion** (the important part), all driven by Aqua's current Animation style (motion.js presets) so lock/login feel like the rest of Aqua:
   - Intro choreography: staggered entrance — wallpaper fades from black with a slight zoom-in settle, clock drops in, widgets cascade, auth area rises last.
   - Password field style: dots (bouncing in per key), underline bar (grows with length), expanding pill (pill widens per char), border pulse (ring pulses on each key).
   - Error feedback: shake (existing), color flash (ring + text go red then settle), quiet text only.
   - Busy state: pill morphs into a spinner while authenticating.
   - Unlock / handoff transition: zoom-out (iOS-style, content scales up + fades, wallpaper sharpens), curtain slide (whole face slides up like iOS swipe), radial dissolve (shader circle from the pill outward), crossfade.
   - Clock: digits roll (odometer) on minute change.
   - Widgets: subtle press/hover springs; weather icon has a small idle animation (sun rays rotate, rain falls).
   - Login screen idle: after N seconds without input the auth area fades down to just the clock (iOS "always-on" feel); any key/mouse wakes it with the intro.
   - Respect Aqua's Speed / Extra smooth settings; "Reduce motion" style falls back to fades.

## Non-goals

- Multiple saved lock-screen "faces" to swipe between (iOS gallery). One face.
- Per-monitor different faces. User has one monitor.
- iOS depth effect (wallpaper subject over the clock): skipped for now (myth's call); possible later step via offline background removal.
- Fingerprint / face unlock.
- Changing the lock *behavior* (auto-lock timers, lock before sleep) — that stays as is.
- Weather providers that need accounts or keys.

## Anti-goals (a failure even if it works)

- A broken edit or bad sync that prevents logging in. The login screen must always come up with a working password field.
- Login screen lagging behind lock screen (two designs drifting apart again).
- Janky motion: dropped frames on the intro, animations that fight each other, anything that feels slower than now on the default settings.
- Network calls from the login screen that delay or block it. Weather is best-effort.
- Leaking personal data: the shared folder is readable by the greeter user only; nothing from home is exposed beyond what Aqua deliberately copies. Weather requests carry only coordinates, no identifiers.

## Constraints

- Hyprland 0.57 Lua config; Quickshell built against Qt 6.12 (rebuild needed when Qt updates). NVIDIA (RTX 5060 Ti) — each mapped surface costs ~80–100 MB; video and shader backgrounds must stop when not shown.
- Greeter runs as user `greeter` in a minimal Hyprland (`/etc/greetd/aqua/hyprland.lua`), no access to `/home/myth`, network may not be up at greeter start.
- No passwordless sudo: anything needing root is a one-time `sudo sh greeter/install.sh` by myth.
- Lock screen must stay inside `WlSessionLock` (input can't escape).
- Settings persist in `settings.json` via `Config.o` (JsonAdapter); new keys need defaults.

## Approaches (for sharing the face)

- A. Install the shared face to `/etc/greetd/aqua` with the installer; settings/wallpaper sync through a shared folder. Downside: every code change needs a sudo re-run or the login screen drifts.
- **B (picked by myth).** One-time installer creates `/var/lib/aqua-greeter` owned by myth (mode 755, greeter can read, not write). Aqua syncs the shared face code, a `style.json`, the login wallpaper/video, and cached weather there. The greeter loads the face from that folder; a built-in fallback face in `/etc/greetd/aqua` is used if the synced one fails to load. No drift, sudo once.
- C. Give the greeter read access into `~/.config/quickshell/aqua` (ACL). Dropped: opens part of home to another user; half-saved edits break login.

## Design

### Shared face module

`modules/lock/face/` — self-contained QML with **no `qs.*` imports** (only QtQuick, Quickshell, Quickshell.Io/Wayland/Widgets, QtMultimedia, and relative imports inside `face/`).

- `Face.qml` — the whole screen. Inputs:
  - `style` (object: the parsed style, see below),
  - `motion` (object: the resolved motion roles, same shape as `Theme.m`),
  - `user`, `mode` (`"lock"` | `"login"`), `preview` (bool),
  - `wallpaperSource` (file URL or ""), `weather` (object or null), `media` (object or null; lock only), `sessions` (login only).
  - Outputs: signal `submitted(password)`, signal `powerAction(name)`, signal `sessionChosen(index)`; functions `fail(message)`, `busy(bool)`, `succeed()` (plays the handoff, then emits `finished()`).
  - Face never authenticates itself: the host does PAM (lock) or greetd (login).
- Pieces: `FaceBackground.qml` (image/video/shader + idle/typing blur + dim + scrim), `FaceClock.qml` (odometer digits), `PasswordField.qml` (4 styles), `Weather.qml`, `StatusRow.qml`, `Greeting.qml`, `PowerBar.qml`, `MediaCard.qml` (moved from LockContent; data comes in via `media`, so no qs.services), `Surface.qml` (frosted/glass/solid + grain), `FaceAnim.qml` (a NumberAnimation reading a role from `motion`, same math as RoleAnim but without qs.config), `motion.js` (copied by the sync from `services/motion.js` if FaceAnim needs it).
- Layouts as anchor sets switched by `style.layout`, with layout changes animated (in Settings preview).

### Style data

New `Config.o` keys under a `lock` prefix (exact names: builder's call), e.g. `lockClockFont`, `lockClockColor`, `lockClockStacked`, `lockSurface`, `lockAccentFrom`, `lockLayout`, `lockClockOffset`, `lockWidgets` (object of bools), `lockPassStyle`, `lockErrorStyle`, `lockHandoff`, `lockIdleBlur`, `lockTypingBlur`, `lockDim`, `lockScrim`, `lockGrain`, `lockBackground` (`image|video|shader`), `loginSameWallpaper` (bool, default true), `loginWallpaper` (path), `weatherCity`, `weatherLat`, `weatherLon`, `weatherUnit`.

`services/LockStyle.qml` (singleton) turns these into the `style` object both hosts use, and the current motion roles into `motion`.

### Sync to the login screen

`services/GreeterSync.qml` (singleton), active only if `/var/lib/aqua-greeter` exists and is writable:
- On start and whenever the style, motion, login wallpaper or face code changes (debounced ~1 s): write to a temp dir then atomically swap into `/var/lib/aqua-greeter`:
  - `face/` (copy of `modules/lock/face/`),
  - `style.json` (style + resolved motion + user name + font list),
  - `wallpaper.<ext>` (login wallpaper, or the lock one if "same"), video if chosen,
  - `weather.json` (last forecast, from the Weather service).
- Atomic swap: write `/var/lib/aqua-greeter/.next/`, then `mv` per item (or a `current` symlink flip) so the greeter never reads a half-written face.
- Files 644 / dirs 755; nothing else from home is copied.

### Greeter host

`greeter/shell.qml` becomes a thin host:
- Loads `style.json` (FileView) and `Loader { source: "file:///var/lib/aqua-greeter/face/Face.qml" }`; on `Loader.Error` (or missing folder) loads the bundled fallback `/etc/greetd/aqua/face/Face.qml` (the installer copies the face there at install time) with default style.
- Wires Face signals to greetd (createSession/respond/launch), power actions to `systemctl`, sessions from `/usr/share/wayland-sessions/*.desktop` (default: start-hyprland; the uwsm entry included; plus "TTY / shell").
- Fetches fresh weather itself only if `weather.json` is older than 30 min and the network is up; never blocks the UI.

### Lock host

`modules/lock/LockContent.qml` becomes a thin host: Face + PamContext + data from `Media`, `Lyrics`, `Weather`, Ui. Lock preview (`Ui.lockPreview`) unchanged; add a "Preview login screen" that shows mode `"login"` with the login wallpaper (no greetd calls).

### Weather

`services/Weather.qml` (singleton): Open-Meteo forecast every 30 min (curl via Process, like Wall downloads), geocoding on city change; exposes `current {temp, code, high, low}` + `hourly`; writes `weather.json` for the sync. Off by default until a city is set. Condition codes → Material Symbols icons + animated variants.

### Settings page

Rename the Lock Screen page to **Lock & Login**, keep its existing rows, add groups: Clock, Style, Background, Layout & Widgets, Motion, Weather, Login Screen (same wallpaper toggle + picker, session bar, install/sync status: "Login screen synced ✓" or "Run `sudo sh greeter/install.sh` to enable sync"). A live mini preview of the face at the top of the page (scaled Face in a frame, mode switchable lock/login).

### Installer changes (one more sudo run)

`greeter/install.sh` additionally: creates `/var/lib/aqua-greeter` owned by `$SUDO_USER`, mode 755; copies the face to `/etc/greetd/aqua/face/` as the fallback; keeps the wallpaper-as-user safety from 4095dcb.

## Testing

- qmltestrunner (offscreen) tests for: style → `style` object defaults, FaceAnim role math (against motion.js), weather code mapping and JSON parsing, password field state machine.
- Live checks with grim screenshots: lock preview + login preview in each layout, each password style, each handoff (frame bursts).
- Greeter fallback: corrupt the synced `Face.qml` → login preview must show the fallback face.
- Real login after reboot by myth (only they can verify the greetd path).

## Left to the builder

- Exact key names, file split inside `face/`, curated font list (from `fc-list` families actually installed).
- Shader implementations (grain, caustics/gradient drift, radial dissolve) — reuse `shaders/` build flow (`.frag` → `.qsb`).
- Video playback details (QtMultimedia `MediaPlayer` + `VideoOutput`, loop, muted, stopped when hidden).
- Whether the Settings mini-preview is a real Face instance or a screenshot (performance call, given ~80–100 MB per surface on NVIDIA — it must live inside the Settings window, not a new surface).
- Build order / phasing.

## Calls made in review (myth can check)

- Weather off until a city is set; Open-Meteo only.
- Greeter fetches weather itself only when the cache is >30 min old and the network is up.
- Login idle: auth area fades to clock-only after a builder-chosen timeout (~20 s).
- Defaults keep today's look: Frosted, Centered, dots, shake, zoom-out handoff, white clock, same wallpaper for login.
- Session list includes the uwsm Hyprland entry and a TTY option.

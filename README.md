# Aqua

A desktop shell for [Hyprland](https://hyprland.org), built with [Quickshell](https://quickshell.org).
It has the macOS Sequoia / iOS 18 frosted look and HyperOS‑style spring motion, and it's light:
everything is QML, with no background daemons besides Quickshell itself.

![Aqua desktop: menu bar, Dynamic Island with synced lyrics, dock](docs/screenshots/desktop.png)

| Dynamic Island + lyrics | Control Center | Notification Center |
|:---:|:---:|:---:|
| ![Island](docs/screenshots/island.png) | ![Control Center](docs/screenshots/controlcenter.png) | ![Notification Center](docs/screenshots/notifications.png) |

| Spotlight | Dock |
|:---:|:---:|
| ![Spotlight](docs/screenshots/spotlight.png) | ![Dock](docs/screenshots/dock.png) |

![System Settings](docs/screenshots/settings.png)

## Features

- **Menu bar**: workspaces, focused app name, system tray, clock, and optional CPU / GPU / RAM /
  temperature / network stats (polled only while shown).
- **Mouse & cursor settings** (Settings → Mouse): pointer speed, flat/adaptive acceleration, scroll
  speed, natural scrolling, left-handed, focus follows mouse, cursor theme and size, applied live.
- **Extra smooth** (Settings → Appearance): slower, softer animations everywhere, windows included.
- **Animation style** (Settings → Appearance): move like another phone OS. Presets live in
  `services/motion.js` (springs and curves per motion role, with sources) and drive every shell
  animation and Hyprland's window curves. Available: Aqua Classic (the original hand-tuned feel),
  HyperOS 2/3/4 (Folme springs via miuix), iOS 15/18/27 (Apple's spring defaults per era),
  ColorOS 15/16/17 (COUI; 17 from its SystemUI springs), One UI 5–9.5 (Samsung's SESL curves,
  identical across versions) and OriginOS 5/6/7 (approximated: vivo publishes no values).
  Research and sources: `docs/research/`.
  `qs -c aqua ipc call aqua motion <id>` switches from a terminal (no id lists them).
- **Signature moves** (Settings → Appearance, on by default): the Control Center opens with the
  phone's choreography, not just its timing. iOS 27 grows it out of the button you clicked
  (Liquid Glass), ColorOS 17 / OriginOS / iOS 15–18 / HyperOS cascade its tiles in row by row,
  and every phone style except Aqua Classic dims and blurs the screen behind it (iOS also
  shrinks it a little). Edit-mode tiles reflow one after another on the style's spring.
  The island follows each phone too: iOS 18/27 and OriginOS grow it in place with the content
  blurring across (like the Dynamic Island), HyperOS 3/4 and One UI 9.5 open the player as a
  separate card under the pill. Not with the Liquid island.
  On the iOS styles, lists (Settings, notifications, Spotlight, Claude) stretch past their
  ends and spring back like an iPhone's, with the wheel or the touchpad.
- **Screen recording** from the Control Center (red dot in the menu bar while recording, click to
  stop). Resolution, frame rate, codec (H.264 / H.265 / AV1) and automatic or manual bitrate in
  Settings → Screen Recording; files go to `~/Videos`. Shutting down from Aqua saves a running recording first; restarting Aqua (or saving one of its QML files, which hot-reloads it) mid-recording loses it.
- **Tide** (starburst in the menu bar): Claude Code in a frosted side panel that unrolls
  from the bar, or popped out into a real tiled window. Saved sessions in a sidebar (terminal ones
  too), streaming Markdown replies, tool cards, permission / question / plan cards, model and
  permission-mode pickers. It keeps working while collapsed: the logo spins, then pulses and posts a
  notification when Claude finishes or needs you. Runs the real `claude` binary, so skills, plugins,
  MCP servers and memory all apply.
- **Dynamic Island**: now-playing (art + bars), volume indicator, notification peek, and an
  expanded media player. With [Riff](https://github.com/rootscripts/riff) it also shows
  **word-synced lyrics**. See [Lyrics](#lyrics-from-riff).
  Also a **timer** (type `timer 10m` in Spotlight), a **privacy dot** (green: microphone in use,
  orange: screen shared or recorded) and an optional rounded **cut-out** in the menu bar around it.
- **Wallpapers from Wallhaven** (Settings → Wallpaper): search, top, latest or random; click to download
  and set. Safe-for-work by default; an optional API key adds Sketchy/NSFW. Plus a time-of-day tint and a
  slow drift.
- **Menu bar items**: switch any icon off (Network, Sound, Tide, Control Center, recording dot, tray),
  and hide single tray apps.
- **Fun → Squash & stretch, Rim glow, CRT**.
- **Mission Control** (Super+Tab): every window on the desktop spread out as a live picture, desktops
  along the top; click to go, drag a window onto a desktop to move it.
- **Window menu**: click the app name in the menu bar to float, full-screen, pin, move or close the window.
- **Dock**: pinned and running apps, magnification, autohide, iOS-style jiggle-to-remove. A **Downloads stack** at its right end.
- **Control Center**: Wi‑Fi, Bluetooth, sound, Do Not Disturb, keep-awake, media and an **Audio Lab** tile
  (Share / Effect / EQ toggles; scroll Effect or EQ to step through effects and presets, › opens the page).
- **Volume Mixer** (Windows-style, per app): Super+Ctrl+V, the chevron on the Sound tile or right-click the bar volume icon.
  Output device picker, master volume, one slider + mute + live level meter per app (browser tabs
  share one slider). Also in Settings → Sound, and `qs -c aqua ipc call aqua appVolume <app> <percent>`.
- **Microphone** (Settings → Sound): input volume slider and **Lock input volume** (puts the level back
  when an app like Discord's AGC moves it).
- **Audio Lab** (Settings → Audio Lab), each feature its own `pipewire -c` process built by `services/pwconf.js`:
  - **Share audio into mic**: an "Aqua Mic" that mixes your mic with the apps you pick (`services/audio-share.py`
    keeps the links), so a call hears your YouTube video. Per app on purpose: sharing the call app echoes.
  - **Boost** (input volume up to 500%) and **mic effects**: Potato, Soviet Microwave, Walkie-Talkie, Robot,
    Underwater, Phone Call (PipeWire built-in filters only).
  - **10-band EQ** on the output with presets (Flat, Bass Boost/Reducer, Treble, Vocal, Rock, Pop, Electronic,
    Classical, Loudness, FPS Footsteps) and a draggable curve; gains change live.
  - The last virtual device in each chain becomes the default; volume, mute and device pickers keep acting on
    the real mic and output. IPC: `micFx <id|""|?>`, `share`, `eq <preset|off>`, `micVolume <percent>`, `micLock`.
- **Notifications**: banners and a Notification Center, with per-app muting.
- **Spotlight** launcher: apps, open windows, calculator, unit and hex/binary conversion
  (`5 km to mi`, `255 to hex`), clipboard history (`clip`, or **Super+V**, pastes straight into the
  focused app), `>` commands (`> lock`, `> dnd`, `> shut down`…) and web search fallback.
- **Lock screen** (PAM, your normal login password) with idle lock, lock-before-sleep, and what's playing (with lyrics).
- **System Settings** app: appearance, menu bar, island, dock, notifications, sound, network,
  wallpaper, keyboard, lock and **Fun**: Liquid island, Party island, Classic Mac (1-bit),
  rainbow accent, motion blur, parallax, jiggle mode, key sounds, over-exaggerated springs.

## Requirements

| What | Why |
|------|-----|
| Hyprland (Lua config, 0.57+) | compositor, global shortcuts, blur sync |
| Quickshell 0.3+ | the shell runtime |
| PipeWire (`pw-play`) | volume, sounds |
| NetworkManager (`nmcli`) | Wi‑Fi in Control Center / Settings |
| BlueZ | Bluetooth (optional) |
| Python 3 | lyrics bridge (optional, only for Riff lyrics) |
| cliphist, wl-clipboard, wtype | clipboard history (Super+V) with auto-paste |
| Claude Code (`claude` in PATH), libnotify (`notify-send`) | Tide, the Claude panel (optional) |
| gpu-screen-recorder | screen recording (optional) |
| Fonts: **Adwaita Sans**, **Material Symbols Rounded**, **Inter** | UI text, icons, lyrics |
| `nvidia-smi` or an AMD GPU | GPU stat in the menu bar (optional) |

On Arch / CachyOS, roughly:

```sh
sudo pacman -S hyprland quickshell pipewire networkmanager bluez python cliphist wl-clipboard wtype \
               adwaita-fonts inter-font
# Material Symbols Rounded: install from Google Fonts or the AUR
```

## Install

```sh
git clone <this repo> ~/.config/quickshell/aqua
qs -c aqua            # try it
```

Start it with Hyprland and bind the shortcuts (`hyprland.lua`):

```lua
hl.on("hyprland.start", function ()
  hl.exec_cmd("qs -c aqua")
end)

hl.bind("SUPER + SPACE", hl.dsp.global("aqua:launcher"))
hl.bind("SUPER + A",     hl.dsp.global("aqua:controlcenter"))
hl.bind("SUPER + N",     hl.dsp.global("aqua:notifications"))
hl.bind("SUPER + M",     hl.dsp.global("aqua:island"))
hl.bind("SUPER + L",     hl.dsp.global("aqua:lock"))
hl.bind("SUPER + comma", hl.dsp.global("aqua:settings"))
hl.bind("XF86AudioPlay", hl.dsp.global("aqua:playpause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.global("aqua:next"),      { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.global("aqua:previous"),  { locked = true })

-- signature moves: the Control Center's backdrop animates itself
hl.layer_rule({ name = "aqua-backdrop", match = { namespace = "^aqua-backdrop$" }, no_anim = true })
```

All shortcuts: `launcher`, `controlcenter`, `notifications`, `island`, `lock`, `settings`,
`power`, `playpause`, `next`, `previous`.

Settings live in `settings.json` (created on first start, not tracked). Change them in the
Settings app; edits to the file are picked up live too.

## Scripting (IPC)

```sh
qs -c aqua ipc call aqua <function> [args]
```

`controlCenter`, `notifications`, `launcher`, `search <query>`, `menu`, `island`, `lyrics`,
`dnd`, `lock`, `lockPreview`, `settings <page>`, `about`, `power <shutdown|restart|logout>`,
`wallpaper <path>`.

## Lyrics from Riff

The expanded island shows the current lyric line filling word by word, with the next line
dimmed below. Riff finds and times the lyrics; Aqua draws and animates them.

```
Riff plugin ──HTTP (localhost:47380)──▶ lyrics-bridge.py ──stdout──▶ Lyrics.qml ──▶ island
```

1. Copy `extras/riff-aqua-lyrics.js` into Riff's plugin folder (`~/.cache/devsize/plugins/`)
   and enable it in Riff → Settings → Plugins, then restart Riff.
2. Play a song with synced lyrics and expand the island (Super+M).

Lines with real word timings use them; line-only lyrics get estimated word timings, the
same way Riff does. Toggle in Settings → Dynamic Island → Lyrics. Check state with
`qs -c aqua ipc call aqua lyrics`.

`extras/riff-aqua.css` is a matching Riff theme (Riff → Settings → Custom themes → Add).

**Aqua Glass** is a Liquid Glass-lite look for Riff: frosted, rounded glass on the sidebar, search,
cards, menus and panels, and the player as a floating pill whose edges bend what's behind it.
Add `extras/riff-aqua-glass.css` in Riff → Settings → Custom themes, and install
`extras/riff-aqua-glass.js` like the lyrics plugin. The plugin moves the Audio editor button next to
Settings in the sidebar (Audio presets takes its place in the player) and provides the edge-bending
filter. Without it the theme still works, with a plain frosted player. What shows through the glass
is Riff's own background (album art or a custom image); with neither, a soft blue gradient.
The plugin also swaps Riff's main icons (player, sidebar, top bar) for Apple-style ones from
[Framework7 Icons](https://github.com/framework7io/framework7-icons) (MIT); like, lyrics and the mic
fill in while active. Play/pause and volume keep Riff's animated icons.
Ctrl+Shift+R in Riff turns themes and plugins off, but it also overwrites Riff's saved custom-CSS
backup.

`extras/riff-aqua-boost.js` lifts Riff's Reverb, Distortion, Echo and Volume gain sliders to
400% (Riff caps them at 100% / 200%), with distortion in steps of 5. Install it like the lyrics plugin. Disabling it brings
boosted values back down to Riff's own limits.

## Layout

```
shell.qml        entry: windows, IPC, global shortcuts
config/          Config (settings.json) and Theme (colors, radii, motion)
services/        singletons: media, audio, network, bluetooth, notifications, lyrics, …
modules/         bar, island, dock, controlcenter, notifications, launcher, lock, settings, …
widgets/         shared controls and physics (SpringValue, Spring, Wiggle, …)
shaders/         goo (Liquid island), classic (1-bit), motion blur; .qsb are compiled
extras/          Riff plugin + theme
tests/           lyrics tests
docs/            design specs, plans and README screenshots
```

## Tests

```sh
python3 -m unittest tests/test_lyrics_bridge.py
QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_riffplugin.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_lyricscore.qml
```

Use the Qt 6 `qmltestrunner`: on Arch, `/usr/bin/qmltestrunner` is the Qt 5 one and exits silently.

## Known issues

- If Quickshell was built against an older Qt than the one installed, quitting it can
  segfault and the crash handler relaunches it, leaving two bars. Restart with
  `kill -9` on every PID from `qs list --all`, then `qs -c aqua -d`. Rebuilding Quickshell fixes it.
- Hot reload can fail after editing several files at once ("module qs.* is not installed");
  a clean restart fixes it.

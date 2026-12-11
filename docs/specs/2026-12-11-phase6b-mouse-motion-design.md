# Phase 6b-2 — Mouse & cursor settings, Extra smooth animations

## Why
myth asked for mouse and cursor settings and a slow, extra-smooth animation toggle, both in the
shell's Settings app, applied live like blur already is.

## Settings → Mouse (new page)
| Setting | Hyprland | Default (= today's hyprland.lua / libinput) |
|---|---|---|
| Pointer speed −1…1 | `input.sensitivity` | −0.75 |
| Acceleration Adaptive / Flat | `input.accel_profile` | Adaptive |
| Scroll speed 0.25×…3× | `input.scroll_factor` | 1 |
| Natural scrolling | `input.natural_scroll` | off |
| Left-handed buttons | `input.left_handed` | off |
| Focus follows mouse | `input.follow_mouse` 1 / 0 | on |
| Cursor theme (installed themes with a `cursors` folder) | `hyprctl setcursor` | Adwaita |
| Cursor size 16…64 | `hyprctl setcursor` | 24 |

Defaults equal today's values, so nothing changes until myth moves something. The footer notes that
games using raw input (CS2) ignore pointer speed and acceleration.

## Extra smooth (Appearance → under Animation speed)
A toggle. On: shell animations run at 1.7× duration with gentle easing (little overshoot), and
Hyprland's window, layer and workspace animations switch to slower, softer springs. Off: back to the
speed setting, and Hyprland reloads hyprland.lua's own curves (same mechanism as Fun → Over-exaggerated).
Over-exaggerated wins if both are on.

## How
`HyprSync` builds the Lua it sends from a pure `services/hyprsync.js` (`inputLua(o)`, `cursorArgs(o)`,
`smoothLua()`), so values are validated (enums whitelisted, numbers clamped) before they become
Lua text. Re-applied on start and after every Hyprland config reload, like blur.

## Non-goals
Per-device settings, touchpad gestures, cursor theme downloads, mouse DPI (hardware).

## Tests
`inputLua` (defaults, clamping, enum whitelist), `cursorArgs` (unknown theme → Adwaita, size clamp).
Live: change speed/accel and read back with `hyprctl getoption`; cursor size visibly changes;
Extra smooth on/off reads back `hyprctl animations` and the shell's durations.

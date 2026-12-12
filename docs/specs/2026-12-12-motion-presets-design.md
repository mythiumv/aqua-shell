# Motion presets: animate like HyperOS, iOS, ColorOS, OriginOS and One UI

## Why
myth is building towards a full visual theme switcher: HyperOS 2–4, iOS 15/18/27, ColorOS 15–17,
OriginOS 5–7 and One UI 5–9.5. Motion comes first. The goal is that each preset **feels like the real
phone**: the same timing, springiness, overshoot and exit speed. A preset is not just a speed or a mood.
myth's bar (2026-12-12): the motion should **genuinely feel like the original, similar and where possible
identical**. Where an OS publishes or exposes its real curve or spring, the preset uses exactly that
curve type and those numbers, unrounded; approximations are only for values nobody has published.

This spec covers **timing and physics** only. Signature choreography (iOS 27 notifications sliding in
from the left, ColorOS 17's "fluid fusion" morphs, OriginOS 7's liquid stretch, and so on) is a later
step with its own spec.

## Goals
- A Settings picker with 17 motion presets:
  - HyperOS 2, 3, 4
  - iOS 15, 18, 27
  - ColorOS 15, 16, 17
  - OriginOS 5, 6, 7
  - One UI 5, 6, 7, 8, 9.5
- Switching applies live to every shell animation that expresses feel, and to Hyprland's window,
  layer and workspace animations.
- Each preset uses its OS's real values wherever they are published, cited in the preset table.
- HyperOS 4 is the default and reproduces today's motion exactly, so nothing changes until myth
  switches.

## Non-goals
- Signature moves and choreography. Later step.
- Visual theming (colours, materials, shapes, icons). Later step.
- Ambient loops that carry no OS "feel":
  - EqBars, pulse and breathe loops, spinners, the caret blink
  - wallpaper drift, the CRT time base, the island party glow, the rainbow hue
  These keep their fixed timing.
- Per-module preset overrides.

## Anti-goals (a failure even if it works)
- A preset that is just "faster" or "slower" HyperOS, i.e. a renamed speed setting.
- Any visible change to today's motion while HyperOS 4 is selected.
- Animations that become janky or lose today's velocity continuity (island, dock magnification,
  workspace dot) because they were forced onto duration-based curves.
- Opening a panel feeling slower than before because of extra work per frame.

## Constraints
- Qt 6.12 / Quickshell. `NumberAnimation` supports `Easing.BezierSpline` with multi-segment
  `easing.bezierCurve`. Overshoot (y > 1) is allowed, so a sampled spring can be expressed as a
  duration-based curve.
- `SpringValue` (real mass-spring-damper, velocity kept across retargets) stays for the spots that use
  it today. Its stiffness and damping come from the preset instead of being hardcoded.
- Hyprland 0.57 Lua: `hl.curve` supports `type = "spring"` (mass, stiffness, damping) and `"bezier"`,
  and `hl.animation` sets per-leaf speed, curve and style. This is pushed live through
  `hyprctl dispatch "function() … end"`, the same path `HyprSync` already uses for Extra smooth and
  Over-exaggerated.
- Lua text is built only from whitelisted or clamped values in a pure JS file, as `hyprsync.js`
  does today.
- Hyprland: leaving a preset reloads `hyprland.lua` (restores its own curves exactly), then
  re-applies the new one. This is the existing `animMode` mechanism.

## Approaches (picked: A)
- **A. Preset table with motion roles (picked).** Every feel-carrying animation is assigned a role.
  A preset defines each role as a spring or a bezier + duration, the way its OS does. Shell
  animations, `SpringValue` and the Hyprland curves all read the roles.
  - Faithful to both spring-based and curve-based systems.
  - A new preset is just data.
  - Costs a refactor across ~40 files.
- **B. Retune only Theme's existing tokens + the Hyprland curves.** Rejected: ~56 hardcoded
  animations and `SpringValue` would stay HyperOS-flavoured, which fails the real-phone goal.
- **C. Everything becomes a physical spring.** Rejected: misrepresents One UI and ColorOS, which are
  curve-based. It is also the largest and riskiest rewrite.

myth picked A.

## Design

### Roles
Assigned from the current inventory of every animation in the shell.

| Role | What it covers today | Default (HyperOS 4 = today) |
|---|---|---|
| `open` | Panel/dialog/launcher/dock/lock/Claude/About pop-in scale + slide; notification slide-in; settings page slide-in | OutBack, 520 ms, overshoot 1.25, from scale 0.86 |
| `close` | Panel/dialog/dock exit scale + slide; notification dismiss; lock exit | InCubic, 200 ms (dock 260, Claude ×1.6, lock 260, notif 240: kept as per-site multipliers) |
| `fade` | Plain opacity changes in both directions: island cross-fades (`durFade`), notification/lock/dialog fades, AnimatedPanel's 60 ms open fade (blur threshold) | Linear, 160 ms |
| `fadeOut` | Panel close opacity (stay solid, drop at the end) | InQuint, 200 ms |
| `move` | Layout moves: CC tiles, notification reflow, Mission Control tiles, island lyric slide, slider and segmented thumbs | OutCubic / OutBack, 340 ms (`durSnap`) |
| `resize` | Size changes: island pill W/H, CC height, launcher height, lyrics block height, workspace dot | SpringValue k 300 / d 23.5; Spring 420–520 ms |
| `press` | Button/tile/thumb scale feedback (CircleButton, BigToggle, SButton, CardButton, WallThumb, SSlider knob, PageAppearance swatches) | OutBack 250–320 ms |
| `tint` | ColorAnimation on hover/press/toggle (120–180 ms) | linear 120–180 ms |
| `page` | Wallpaper parallax x (and Hyprland workspace switches) | OutQuart 1000 ms |

Rule for HyperOS 4 identity: a site goes to the role whose HyperOS 4 easing equals the easing it uses
today (e.g. today's OutBack layout moves go to `resize`, not `move`).

A role is either:
- `{ spring: { response, dampingRatio } }`, stored the way the OS publishes it (Apple: response +
  damping fraction; Xiaomi Folme: response + damping), or
- `{ bezier: [x1, y1, x2, y2], duration }`.

Every role also carries an optional `popFrom` (start scale) for `open`/`close`.

Per-site multipliers stay where a module intentionally differs, e.g. the dock exit is 1.3× `close`.
They are written relative to the role, so they scale with every preset.

**Exceptions.** These two `SpringValue`s are tuned interaction physics, not OS feel, so they keep
their constants but still scale with the Speed setting:
- dock magnification
- the dock's critically damped focus glide

### Engine
- **`services/motion.js` (pure, `.pragma library`):**
  - `PRESETS`: preset id → per-role data + Hyprland block + `sources` (URLs/notes).
  - `springToBezier(response, ratio, dur)`: samples the analytic damped-oscillator step response and
    fits a multi-segment cubic (`easing.bezierCurve`) plus a settle duration (time to stay within
    0.5 % of the target).
  - `springToKD(response, ratio)` → `{ stiffness, damping }` for mass 1: k = (2π/response)²,
    d = 4π·ratio/response.
  - `resolve(presetId, speed, smooth, wild)` → final role values. Speed stretches time. Extra smooth
    raises the damping ratio towards 1 and stretches 1.7×. Over-exaggerated drops damping as it does
    today.
  - `hyprLua(presetId, …)` → the Lua block.
  - All of it is unit-testable.
- **`config/Theme.qml`** exposes resolved roles as `Theme.m.open`, `Theme.m.close`, … Each role has
  ready-to-bind `duration`, `easingType`, `bezierCurve`, `stiffness` and `damping`. The old tokens
  (`durSpring`, `durSnap`, `durExit`, `durFade`, `overshoot`, `popFrom`) stay as aliases that read
  from the roles, so the refactor can land file by file.
- **One animation component per use:** `widgets/RoleAnim.qml`, a `NumberAnimation` with
  `property string role` and `property real scale: 1` (per-site multiplier). It binds duration and
  easing from `Theme.m[role]`. `Spring.qml` and `Snap.qml` become thin wrappers (`role: "open"` /
  `"move"`), so most call sites only change their duration argument into a multiplier.
- **`SpringValue`** gets `property string role: "resize"` and reads k/d from the role unless
  stiffness/damping are set explicitly (the dock exceptions).
- **Hyprland:** `HyprSync.animMode` becomes `wild > smooth > preset`. HyperOS 4 = no override
  (hyprland.lua's own curves). Any other preset pushes its curves through `hyprLua`.

### Settings
Appearance → Animation, above the Speed row:
- "Animation style" with a segmented OS row (HyperOS · iOS · ColorOS · OriginOS · One UI)
- a second segmented row with that OS's versions; picking an OS keeps its newest version
  selected unless myth picks another

Rough look:

```
Animation style   [ HyperOS | iOS | ColorOS | OriginOS | One UI ]
Version           [ 2 | 3 | 4 ]
Speed             [ Relaxed | Balanced | Fast ]
Extra smooth      [ toggle ]
```

New config key `motionStyle: "hyperos-4"`. Unknown or missing values fall back to `hyperos-4`.
Settings search keys gain the OS names. IPC: `qs -c aqua ipc call aqua motion <id>` for quick A/B
switching while tuning.

### Where values come from
Per preset, in this order (recorded in its `sources`):
HyperOS 4's Phase 1 values are today's hand-tuned Aqua motion (so Phase 1 changes nothing). Phase 2
researches real HyperOS values and replaces HyperOS 4's table along with 2 and 3; that is the one
intended change to today's feel, and myth sees it before it ships.

1. **Published by the vendor:**
   - Apple: SwiftUI/UIKit spring defaults and HIG motion
   - Xiaomi: the HyperOS design site and the Folme animation library
   - OPPO: the ColorOS design site and COUI curves
   - vivo: the OriginOS design site
   - Samsung: One UI design guidelines
2. **Values extracted publicly from the system** (framework/launcher resources posted by
   developers or modders) that match the version.
3. **Tuned by eye** against real devices and recordings, when nothing is published. myth owns an
   iPhone 17 Pro on iOS 27, so the iOS presets get a side-by-side check against the real phone.
   Tuned values are marked "tuned" in the table.

Versions inside one OS must differ where the real OS changed motion, e.g.:
- iOS 15 → 18 → 27 (27 is bouncier after Liquid Glass)
- One UI 5 → 7 (the One UI 7 motion overhaul) → 9.5 (smoother app transitions in the beta)
- HyperOS 2 → 3 → 4

Where research finds no real change between versions, the presets may share values, and the
sources say so.

## Phases (each: spec section → plan → build → test → push)
1. **Motion engine + refactor + picker, HyperOS 4 baseline.**
   - `motion.js`, roles in Theme, `RoleAnim`, role-aware `SpringValue`, all feel-carrying call
     sites moved onto roles, the `motionStyle` setting and UI, the Hyprland preset path.
   - Exit criterion: HyperOS 4 is indistinguishable from today.
   - A temporary "test" preset (very slow, very bouncy) proves every role is wired; removed before
     the phase ends.
2. **iOS 15, 18, 27 + HyperOS 2, 3.**
3. **ColorOS 15, 16, 17 + OriginOS 5, 6, 7.**
4. **One UI 5, 6, 7, 8, 9.5.**

Phases 2–4 each start with a research pass that produces the per-preset role table with sources.
Then the presets go in as data, followed by live A/B tuning via the IPC hook.

## Phases 3–4 findings (2026-12-12)
Research: `docs/research/2026-12-12-motion-coloros-originos-oneui.md`.
- **One UI 6/7/8 component motion is byte-identical** in Samsung's SESL sources; no source exists
  for One UI 5 or 9.5. All five One UI presets ship the One UI 8 values and say "same values as
  oneui-8". Version differences are system choreography, i.e. signature moves (later).
- **ColorOS 17** uses exact SystemUI springs (ColorOS 17 build PLK110_17.0.0.105). ColorOS 15/16
  use COUI's window animations; 16 says "same values as coloros-15".
- **OriginOS has no published or recreated values.** Its presets are tuned from vivo's own
  descriptions and each says "tuned:" first in its sources; the accuracy bar is not met there and
  the README says so.

## Tests
- `tests/tst_motion.qml`:
  - `springToBezier` hits 0 at t=0 and 1 at the end
  - overshoot peak matches the analytic value for the ratio
  - `springToKD` round-trips today's hyperBounce (k 300 / d 23.5)
  - `resolve` scales with speed, smooth and wild
  - every preset has every role
  - unknown ids fall back
  - `hyprLua` only emits whitelisted leaves and clamped numbers
- Regression:
  - HyperOS 4 resolves to exactly today's tokens (520/340/200/160, overshoot 1.25, popFrom 0.86,
    k 300/d 23.5)
  - `hyprLua("hyperos-4")` is empty
- Live:
  - switch presets over IPC and read back `hyprctl animations`
  - grim bursts of a panel opening under two presets show different curves
  - HyperOS 4 bursts match today's

## Left to the builder
- Exact bezier fitting method (segment count, least-squares vs. sampled control points), as long
  as the error stays under 1 % of travel.
- How per-site multipliers are expressed (prop vs. role variants like `close.dock`).
- Hyprland leaf `speed` values derived from role durations.

## Later (not this spec)
- Signature moves per OS.
- Visual themes, and a "match animation style to theme" option once those exist.

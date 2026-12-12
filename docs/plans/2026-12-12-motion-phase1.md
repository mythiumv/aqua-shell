# Motion Presets Phase 1 (engine, refactor, picker, HyperOS 4 baseline) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move every feel-carrying animation in Aqua onto preset-driven motion roles, with a Settings picker. HyperOS 4 is the only visible preset and reproduces today's motion exactly.

**Architecture:**
- A pure JS module (`services/motion.js`) holds the presets and the spring math. It resolves a preset plus the Speed / Extra smooth / Over-exaggerated modifiers into per-role animation parameters, and builds the Hyprland Lua.
- `Theme` exposes the resolved roles as `Theme.m`.
- Two thin components, `RoleAnim` (NumberAnimation) and `RoleColor` (ColorAnimation), and a role-aware `SpringValue` replace the hardcoded durations and easings at every call site.

**Tech Stack:** Quickshell (QML, Qt 6.12), `.pragma library` JS, Hyprland 0.57 Lua via `hyprctl dispatch`, qmltestrunner.

**Spec:** `docs/specs/2026-12-12-motion-presets-design.md`

## Global Constraints
- Default preset `hyperos-4`. Unknown or missing `motionStyle` falls back to `hyperos-4`.
- With `hyperos-4` selected, every animation must be numerically identical to today, at every Speed (relaxed/balanced/fast) and with Extra smooth or Over-exaggerated on or off. myth runs `motion: "relaxed"`.
- Roles: `open`, `close`, `fade`, `fadeOut`, `move`, `resize`, `press`, `tint`, `page`.
- HyperOS 4 role table (speed 1):

  | Role | Easing | ms |
  |---|---|---|
  | open | OutBack | 520 |
  | close | InCubic | 200 |
  | fade | Linear | 160 |
  | fadeOut | InQuint | 200 |
  | move | OutCubic | 340 |
  | resize | OutBack | 520 |
  | press | OutBack | 300 |
  | tint | Linear | 160 |
  | page | OutQuart | 1000 |

  - Overshoot is 1.25 (wild 3.4, smooth 0.5).
  - popFrom is 0.86 (wild 0.35, smooth 0.92).
  - `resize` physics: stiffness 300 / damping 23.5.
- Today's speed math, kept exactly:
  - `speed` = smooth ? 1.7 : relaxed 1.35 / balanced 1.0 / fast 0.7
  - `open`, `move`, `resize`, `press` additionally × 1.7 when wild; the other roles use speed only
  - Durations are `Math.round`ed
- `SpringValue` keeps its formula: `k = stiffness/speed²/(wild?1.6:1)`, `c = damping/speed*(wild?0.3:1)/(wild?1.26:1)`.
- Spring role curves: settle tolerance 0.001 of travel, bezier fit error < 1 % of travel.
- Lua text only from whitelisted leaves and clamped numbers (same rule as `hyprsync.js`).
- Out of scope, untouched: EqBars, pulse/breathe loops, spinners, caret blink, wallpaper drift, CRT time, island party glow, Theme rainbow hue, the Fun squash sequence, lock shake, dock launch bounce, dock magnification and focus glide springs, wallpaper image cross-fade (600 ms), tint colour fade (4000 ms).
- After every task: commit and push to origin (myth's standing rule for this repo).
- Restarting Aqua: SIGKILL every PID in `qs list --all`, then `qs -c aqua &` detached.
  - Never `pkill -f` / `pgrep -f | kill` from the agent shell.
  - Never send Esc via wtype.

## Review Focus
1. **Site-level drift under HyperOS 4.** A converted call site whose easing, overshoot or speed behaviour differs from today. Expected: identical. Task 5/6 each end with a grep audit step listing every remaining `Easing.`/`duration:` in touched files, checked against the out-of-scope list.
2. **Sites that ignore speed today** (fixed `duration: N`) must keep ignoring it (`speedScaled: false`), or myth's Relaxed setting makes press feedback visibly slower. Pinned by `test_fixedSiteIgnoresSpeed`.
3. **Toggling Behaviors** (`win.open ? open : close`) must switch easing and duration together on the same frame. Expected: no frame where the open easing runs with the close duration. Covered by binding `role` and deriving everything from it (Task 4); checked in Task 8's burst comparison.
4. **Switching preset mid-animation or while a panel is open** must not snap or break the panel. Expected: the running animation finishes on old values, the next one uses new ones. Checked live in Task 8.
5. **Corrupt `motionStyle` in settings.json** (wrong type, an injection string). Expected: fallback to `hyperos-4`, no Lua emitted. Pinned by `test_presetIdFallback` and `test_hyprLuaRejectsUnknown`.

---

### Task 1: Spring math

**Files:**
- Create: `services/motion.js`
- Test: `tests/tst_motion.qml`

**Interfaces:**
- Produces, all in `motion.js`:
  - `springStep(t, response, ratio) -> { x, v }`: unit step response at t seconds, mass 1
  - `settleTime(response, ratio) -> seconds`: first t after which |x−1| < 0.001 and |v| < 0.01 for good
  - `springToBezier(response, ratio) -> { duration: ms (int), curve: number[] }`: curve is a Qt `easing.bezierCurve` list `[c1x,c1y,c2x,c2y,ex,ey, …]` ending at `1,1`
  - `springToKD(response, ratio) -> { stiffness, damping }`
  - `kdToSpring(stiffness, damping) -> { response, ratio }`

- [ ] **Step 1: Write the failing tests** in `tests/tst_motion.qml` (TestCase `name: "Motion"`, `import "../services/motion.js" as M`):
  - `test_stepEnds`: `springStep(0, .5, .8).x === 0`; `|springStep(settleTime(.5,.8), .5, .8).x − 1| < 0.001`.
  - `test_overshootPeak`: for ratio 0.5 and response 0.4, the max x over 2000 samples ≈ `1 + exp(−π·ζ/√(1−ζ²))` (= 1.163) within 0.002.
  - `test_critAndOver`: ratio 1.0 and 1.3 never exceed 1.0005 and settle.
  - `test_kdRoundTrip`: `kdToSpring(300, 23.5)` → response 0.36276, ratio 0.67839 (±1e−4); back through `springToKD` gives 300 / 23.5 (±1e−6).
  - `test_bezierFit`:
    - `springToBezier(.5, .7)`: curve length is a multiple of 6 and ends `…,1,1`
    - x control points are non-decreasing
    - evaluating each cubic segment at 50 points stays within 0.01 of `springStep(u·T)` (T = duration/1000)
  - `test_bezierDurationIsSettle`: duration === `Math.round(settleTime(.5,.7)*1000)`.

- [ ] **Step 2: Run, expect FAIL** (undefined functions)
  Run: `QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_motion.qml`

- [ ] **Step 3: Implement** in `services/motion.js` (`.pragma library`).
  - ω0 = 2π/response.
  - Underdamped ζ<1, with ωd = ω0√(1−ζ²):
    - `x = 1 − e^{−ζω0t}(cos ωd t + (ζω0/ωd) sin ωd t)`
    - `v = e^{−ζω0t}(ω0²/ωd) sin ωd t`
  - ζ=1 (use |ζ−1|<1e−6):
    - `x = 1 − e^{−ω0t}(1+ω0t)`
    - `v = ω0² t e^{−ω0t}`
  - ζ>1: roots `r1,2 = −ω0(ζ ∓ √(ζ²−1))`
    - `x = 1 + (r2 e^{r1t} − r1 e^{r2t})/(r1−r2)`
    - `v = r1r2(e^{r1t} − e^{r2t})/(r1−r2)`
  - `settleTime`: scan backwards from a generous horizon (10/ (ζω0) capped at 5 s) in 1 ms steps.
  - `springToBezier`: 12 uniform segments in u∈[0,1], cubic Hermite → Bézier per segment.
    - Each segment has h = 1/12, y = x(u·T) and y′ = v(u·T)·T.
    - Controls: `(u0+h/3, y0+h/3·y0′)`, `(u1−h/3, y1−h/3·y1′)`, end `(u1, y1)`.
    - Force the last end point to exactly (1,1). Round to 5 decimals.
  - `springToKD`: k=(2π/response)², d=4π·ratio/response.
  - `kdToSpring` is its inverse.

- [ ] **Step 4: Run, expect all Motion tests PASS** (same command)

- [ ] **Step 5: Commit + push**: `git add services/motion.js tests/tst_motion.qml && git commit -m "feat(motion): spring math and spring→bezier fitting" && git push`

---

### Task 2: Presets, catalog and resolve

**Files:**
- Modify: `services/motion.js`
- Test: `tests/tst_motion.qml`

**Interfaces:**
- Consumes: Task 1 functions.
- Produces:
  - `ROLES`: the 9 role names, in the Global Constraints order.
  - `PRESETS`: `{ [id]: { os, osLabel, version, hidden?, roles: { [role]: RoleDef }, popFrom, hypr: null | { …see Task 3 } , sources: string[] } }`.
    - A RoleDef is one of:
      - `{ qt: "OutBack"|"InCubic"|"OutCubic"|"InQuint"|"OutQuart"|"Linear", ms, overshoot? }`
      - `{ bezier: [x1,y1,x2,y2], ms }`
      - `{ spring: { response, ratio } }`
    - Each role may also carry `physics: { stiffness, damping } | { response, ratio }`, used by SpringValue.
  - `presetId(id) -> string`: id if it is a key of PRESETS, else `"hyperos-4"`.
  - `catalog() -> [{ os, label, versions: [{ id, label }] }]`: non-hidden presets in OS order hyperos, ios, coloros, originos, oneui, versions ascending.
  - `resolve(id, { speed, smooth, wild }) -> { [role]: Resolved }`. Each Resolved has:
    - `kind`: "qt" | "curve"
    - `easing`: the qt name, or ""
    - `curve`: number[], empty for qt
    - `overshoot`
    - `base`: HyperOS 4 ms for this role
    - `ms`: this preset's own ms at speed 1
    - `duration`: ms × speed factor, rounded
    - `spring`: bool
    - `stiffness`, `damping`: raw, pre-speed
    - `popFrom`: same value on every role

- [ ] **Step 1: Write the failing tests:**
  - `test_presetIdFallback`: `presetId("ios-27")` is `"hyperos-4"` (not in Phase 1); same for `undefined`, `42`, `'" os.execute'`. `presetId("hyperos-4")` is `"hyperos-4"`.
  - `test_everyPresetHasEveryRole`: loop PRESETS × ROLES, each RoleDef matches exactly one of the three shapes. `resize` has `physics` or is a spring.
  - `test_catalogHidesTest`: `catalog()` equals `[{ os: "hyperos", label: "HyperOS", versions: [{ id: "hyperos-4", label: "4" }] }]` (the `test` preset is hidden).
  - `test_h4Identity`: for each speed setting in [1.35, 1.0, 0.7] × motionSmooth ∈ {false,true} × wild ∈ {false,true}:
    - Compute the arguments the way Theme does: `smooth = motionSmooth && !wild`, `speed = smooth ? 1.7 : setting`.
    - Call `resolve("hyperos-4", { speed, smooth, wild })`.
    - Today's formulas:
      - `k = speed*(wild?1.7:1)`
      - `open.duration === Math.round(520*k)`, `move.duration === Math.round(340*k)`, `resize.duration === Math.round(520*k)`, `press.duration === Math.round(300*k)`
      - `close.duration === Math.round(200*speed)`, `fade.duration === Math.round(160*speed)`, `fadeOut.duration === Math.round(200*speed)`, `tint.duration === Math.round(160*speed)`, `page.duration === Math.round(1000*speed)`
      - `open.overshoot === (wild ? 3.4 : smooth ? 0.5 : 1.25)`
      - `open.popFrom === (wild ? .35 : smooth ? .92 : .86)`
      - `resize.stiffness === 300 && resize.damping === 23.5`
      - every `kind === "qt"` with the table's easing
  - `test_springRoleResolves`: on the hidden `test` preset:
    - `open.kind === "curve"`, `open.spring === true`, `open.curve.length % 6 === 0`
    - `open.duration` with speed 1 === `springToBezier(.9,.35).duration`
    - with `smooth:true` the effective ratio is ≥ 1, so the curve's max y ≤ 1.0005
    - with `wild:true` the ratio is ×0.3 (min 0.1)
  - `test_baseIsH4`: `resolve("test", …).press.base === 300`.

- [ ] **Step 2: Run, expect FAIL**

- [ ] **Step 3: Implement the presets, `catalog` and `resolve` in `motion.js`:**
  - `hyperos-4`: the Global Constraints table, all `qt`; `resize.physics = { stiffness: 300, damping: 23.5 }`; `popFrom .86`; `hypr: null`; sources `["Aqua's hand-tuned HyperOS motion (Phase 1 baseline); real HyperOS values arrive in Phase 2"]`.
  - `test`: `hidden: true`, every role `{ spring: { response: 0.9, ratio: 0.35 } }`, `popFrom 0.6`, a `hypr` block (Task 3).
  - `resolve`:
    - Speed factor: `speed*(wild&&["open","move","resize","press"].includes(role)?1.7:1)`.
    - qt roles: overshoot = wild 3.4, smooth 0.5, else the RoleDef's (default 1.25).
    - Spring roles:
      - smooth: ratio→max(ratio,1)
      - wild: ratio→max(0.1, ratio*0.3)
      - then `springToBezier`; `ms` = its duration
      - stiffness/damping from `springToKD`
    - Bezier roles: wild turns open/move/resize/press into qt OutBack, overshoot 3.4, at the same ms.
    - popFrom: wild .35; smooth `Math.round((1-(1-p)*0.57)*100)/100`; else p.
    - Memoize `springToBezier` by `response|ratio`.

- [ ] **Step 4: Run, expect PASS**

- [ ] **Step 5: Commit + push** (`feat(motion): presets, catalog and resolve with HyperOS 4 baseline`)

---

### Task 3: Hyprland Lua and HyprSync precedence

**Files:**
- Modify: `services/motion.js`, `services/HyprSync.qml:44-70`
- Test: `tests/tst_motion.qml`

**Interfaces:**
- Consumes: `PRESETS`, `resolve`, `springToKD`.
- Produces: `hyprLua(id) -> string`.
  - Returns `""` when the preset's `hypr` is null or the id is unknown.
  - Otherwise returns a `function() … end` string. It defines curves `aquaM_<role>` and sets these leaves:

    | Leaves | Role |
    |---|---|
    | windows, windowsMove | move |
    | windowsIn, layersIn | open (style `popin <round(popFrom*100)>%`) |
    | windowsOut, layersOut | close (same popin) |
    | fadeIn, fadeLayersIn | fade |
    | fadeOut, fadeLayersOut | fadeOut |
    | layers | resize |
    | workspaces | page (style `slide`) |
    | specialWorkspace | page (style `slidevert`) |

  - A preset's `hypr` block is `{}` (derive everything from roles) or overrides per leaf. The derivation always uses speed 1: Hyprland has no speed setting from us.

- [ ] **Step 1: Write the failing tests:**
  - `test_hyprLuaH4Empty`: `hyprLua("hyperos-4") === ""`.
  - `test_hyprLuaRejectsUnknown`: `hyprLua('x" os.execute("rm")') === ""`.
  - `test_hyprLuaTest`: for `test`:
    - starts with `function()` and ends with `end`
    - contains `type = "spring", mass = 1, stiffness = ` with the clamped k of response 0.9
    - contains all 13 leaf names from the table and `popin 60%`
    - contains no `os.` / `io.`
  - `test_hyprLuaClamp`: a temporary preset injected into PRESETS with `spring: { response: 0.0001, ratio: 99 }` emits stiffness ≤ 2000 and damping ≤ 200; remove it in the test cleanup.
  - `test_qtRolesNeedNoHypr`: every preset with a non-null `hypr` has no `qt` RoleDef (Hyprland can't express Qt named easings).

- [ ] **Step 2: Run, expect FAIL**

- [ ] **Step 3: Implement `hyprLua`.**
  - Springs: `hl.curve(name, { type = "spring", mass = 1, stiffness = k, damping = d })`, with k clamped to 1–2000 and d to 0.1–200 (reuse `num` logic; copy it, `motion.js` must not import QML-side files).
  - Beziers: `{ type = "bezier", points = { {x1,y1}, {x2,y2} } }`, with x clamped to 0–1 and y to −1–2.
  - Bezier leaf `speed = ms/100` (Hyprland speed is in 100 ms units), clamped to 0.5–20.
  - **Spring leaf speed:** before writing it, check how Hyprland 0.57 uses `speed` with spring curves (wiki `configuring/core/animations`, or set one leaf and read `hyprctl animations`). Pick the value that makes the spring run at its physical rate. Record the finding as a comment in `hyprLua`.
  - Hyprland's own `hyperBounce` (k300/d23.5) runs with speed 4.5 in hyprland.lua; use that as a cross-check.

- [ ] **Step 4: Change HyprSync's mode logic.**
  - `animMode` becomes `wild ? "wild" : o.motionSmooth ? "smooth" : M.hyprLua(M.presetId(o.motionStyle)) ? "preset:" + M.presetId(o.motionStyle) : ""`.
  - In `apply()`, add a branch: `animMode.startsWith("preset:")` → `execDetached(["hyprctl","dispatch", M.hyprLua(id)])`.
  - The existing reload-on-leave logic covers switching between presets.
  - Import with `import "motion.js" as M`.
  - Add `motionStyle` to Config first: `property string motionStyle: "hyperos-4"   // services/motion.js PRESETS id`, next to `motion`.

- [ ] **Step 5: Run all tests, expect PASS.** That's the Motion tests, plus `tests/tst_hyprsync.qml` still passing.

- [ ] **Step 6: Commit + push** (`feat(motion): Hyprland preset curves; wild > smooth > preset`)

---

### Task 4: Theme roles, RoleAnim, RoleColor, role-aware SpringValue

**Files:**
- Modify: `config/Theme.qml:51-60`, `widgets/SpringValue.qml`, `widgets/Spring.qml`, `widgets/Snap.qml`
- Create: `widgets/RoleAnim.qml`, `widgets/RoleColor.qml`
- Test: `tests/tst_motion.qml` (pure duration helper)

**Interfaces:**
- Consumes: `M.presetId`, `M.resolve`.
- Produces:
  - `Theme.motionStyle: string`.
  - `Theme.m: object` (resolve output).
  - `Theme.easing(name) -> Easing.Type`: whitelist of the six qt names, default `Easing.Linear`.
  - The aliases `durSpring = m.open.duration`, `durSnap = m.move.duration`, `durExit = m.close.duration`, `durFade = m.fade.duration`, `overshoot = m.open.overshoot`, `popFrom = m.open.popFrom`, with `speed`, `k`, `smooth` unchanged.
  - `M.siteDuration(r, ms, speedScaled) -> int`:
    - spring roles: `speedScaled ? r.duration : r.ms`, and the site's `ms` is ignored (a physical spring is the same everywhere, as on the real OS)
    - other roles: `Math.round(ms / r.base * (speedScaled ? r.duration : r.ms))`
    - `ms` defaults to `r.base` when NaN
  - `RoleAnim` (NumberAnimation) properties:
    - `string role: "open"`, `real ms: NaN`, `bool speedScaled: true`, `real overshootOverride: NaN`
    - binds `duration` (via `M.siteDuration`), `easing.type` (qt → `Theme.easing(r.easing)`, else `Easing.BezierSpline`), `easing.bezierCurve: r.curve` and `easing.overshoot`
  - `RoleColor` (ColorAnimation): same properties and bindings, default `role: "tint"`.
  - `Spring.qml` = `RoleAnim { role: "resize" }`; `Snap.qml` = `RoleAnim { role: "move" }`. Existing `duration:` arguments at call sites become `ms:` in Tasks 5–6.
  - `SpringValue` gets `property string role: "resize"`.
    - `stiffness`/`damping` default to `Theme.m[role].stiffness/damping` unless the site sets them (the dock exceptions do).
    - Keep the k/c formula unchanged.

- [ ] **Step 1: Write the failing tests:**
  - `test_siteDurationH4`: with `r = resolve("hyperos-4",{speed:1.35}).press`, `siteDuration(r, 260, true) === Math.round(260*1.35)`.
  - `test_fixedSiteIgnoresSpeed`: `siteDuration(r, 260, false) === 260`.
  - `test_siteDurationSpring`: for `test`, `siteDuration(press, 260, true) === press.duration`.

- [ ] **Step 2: Run, expect FAIL.** Then implement `siteDuration` in `motion.js`, run, expect PASS.

- [ ] **Step 3: Implement the QML parts.**
  - Theme: `import "../services/motion.js" as M`.
  - `m` is a binding on `M.resolve(motionStyle, { speed, smooth, wild })`.
  - Remove the hardcoded numbers from the old tokens.

- [ ] **Step 4: Restart Aqua.** Check `qs log -c aqua` for no new warnings, and that panels still open. Spring/Snap call sites still pass `duration:`, which overrides the binding, so behaviour is unchanged at this point.

- [ ] **Step 5: Commit + push** (`feat(motion): Theme roles, RoleAnim/RoleColor, role-aware SpringValue`)

---

### Task 5: Move panels, dialogs and popups onto roles

**Files (modify):** `widgets/AnimatedPanel.qml`, `modules/menu/About.qml`, `modules/menu/ConfirmDialog.qml`, `modules/launcher/Launcher.qml`, `modules/claude/ClaudePanel.qml`, `modules/dock/Dock.qml` (show/hide only), `modules/lock/LockContent.qml` (enter/exit only), `modules/settings/SettingsWindow.qml`, `modules/notifications/NotificationPopups.qml`, `modules/notifications/NotificationCenter.qml`

**Interfaces:** Consumes `RoleAnim`, `RoleColor`, `Spring`/`Snap` with `ms:` (Task 4).

**Conversion rule.** Applies to Tasks 5 and 6: each site keeps today's numbers under HyperOS 4.

| Today | Becomes |
|---|---|
| `Theme.durSpring` + OutBack | `role: "open"` (pop-in, slide-in), or `"resize"`/`"press"` by meaning. `ms` omitted (= base) |
| `Theme.durSnap` + OutCubic | `role: "move"` |
| `Theme.durSnap` + OutBack | `role: "resize", ms: 340` |
| `Theme.durExit` + InCubic | `role: "close"`; `Theme.durExit * 1.6` → `ms: 320` |
| fixed `duration: N` + InCubic | `role: "close", ms: N, speedScaled: false` |
| `Theme.durFade` / plain NumberAnimation on opacity | `role: "fade"` (fixed N → `ms: N, speedScaled: false`) |
| AnimatedPanel close opacity (InQuint, durExit) | `role: "fadeOut"` |
| fixed `Spring { duration: N }` | `role` by meaning, `ms: N, speedScaled: false` |
| explicit `easing.overshoot: X` | `overshootOverride: X` |
| `win.open ? A : B` toggles | `role: win.open ? "open" : "close"`, plus `ms:` toggled the same way when a side isn't its base |

- [ ] **Step 1: Convert the files above** using the rule, one Behavior/animation at a time.
  - Dock show/hide: `role: win.shown ? "open" : "close"`, `ms: win.shown ? NaN : 260, speedScaled: win.shown`, `overshootOverride: 1.1`.
  - LockContent:
    - enter scale: `open`, `overshootOverride: 1.0`
    - exit scale: `close`, `ms: 260, speedScaled: false`
    - opacity: `fade` with `ms` 300/220, fixed

- [ ] **Step 2: Audit.**
  - Run: `grep -nE "Easing\.|duration:" <the files above>`
  - Expected: only lines on the out-of-scope list (Fun squash, lock shake, dock bounce).

- [ ] **Step 3: Restart and check identity under HyperOS 4.**
  - Open and close Control Center, Spotlight, About, the Shut Down dialog, Claude, Settings pages and a notification (`notify-send test`). Use `qs -c aqua ipc call aqua <fn>` and grim bursts (10 frames at 16 ms).
  - Compare against the same bursts taken from `git stash` of this task's changes. Frames must match pixel for pixel, or within compositor noise.

- [ ] **Step 4: Commit + push** (`refactor(motion): panels, dialogs and popups use motion roles`)

---

### Task 6: Move layout, controls and island onto roles

**Files (modify):** `modules/controlcenter/ControlCenter.qml`, `modules/controlcenter/BigToggle.qml`, `modules/island/Island.qml` (only lines 106, 207, 240–249, 308, 321, 342, 368, 436 and the SpringValues; not 77/128–129 party/glow), `modules/island/LyricsBlock.qml` (SpringValue slide → `role: "move"`; ghost y/opacity → `move`; not the dots), `modules/mission/MissionControl.qml`, `modules/bar/Workspaces.qml`, `modules/bar/Bar.qml` (none: all ambient; verify and skip), `modules/wallpaper/Wallpaper.qml:54` (→ `page`), `modules/claude/CardButton.qml`, `modules/claude/Composer.qml:68-69` (→ `move`, `ms: 90, speedScaled: false`), `widgets/CircleButton.qml`, `widgets/BarButton.qml`, `widgets/Icon.qml`, `widgets/Slider.qml`, `modules/settings/{SSlider,SSegmented,SToggle,SButton,PageAppearance,Wallhaven,WallThumb}.qml`, `modules/notifications/NotifCard.qml`

**Interfaces:** same as Task 5.

- [ ] **Step 1: Convert** with the Task 5 rule.
  - Every `ColorAnimation { duration: N }` becomes `RoleColor { ms: N, speedScaled: false }`, except `Island.qml:241`, which uses `Theme.durFade` → `RoleColor { role: "fade" }`.
  - Every `SpringValue` without explicit stiffness/damping gets a `role`:
    - island pill W/H, lyricsH, workspace dot: `resize`
    - LyricsBlock slide: `move` (its physics comes from the `move` role's `physics`, else resize). Add `move.physics = { stiffness: 300, damping: 23.5 }` to hyperos-4 so it is unchanged.
  - Dock `magSpring`/`focusSpring` keep their explicit constants.

- [ ] **Step 2: Audit.** Same grep over these files; the only remaining hits are on the out-of-scope list.

- [ ] **Step 3: Restart and check identity under HyperOS 4.**
  - Control Center tile drag and edit mode, island expand and collapse with media, Mission Control (`Super+Tab`), workspace switch, a Settings slider/toggle/segmented control.
  - Do burst comparisons against stash, as in Task 5.

- [ ] **Step 4: Commit + push** (`refactor(motion): layout, controls and island use motion roles`)

---

### Task 7: Settings picker and IPC

**Files:**
- Modify: `modules/settings/PageAppearance.qml:95-110`, `modules/settings/SettingsWindow.qml:30-40` (appearance search keys), `shell.qml:69-92`, `README.md` (settings list)

**Interfaces:** Consumes `M.catalog()`, `M.presetId()`, `M.PRESETS`, `Config.o.motionStyle`.

- [ ] **Step 1: Add two `SRow`s above "Animation speed".**
  - "Animation style" (subtitle "Move like another phone OS") with an SSegmented over `catalog()` OS entries. Picking an OS sets `motionStyle` to that OS's last (newest) version id.
  - "Version" with an SSegmented over the current OS's versions.
  - Current OS = `PRESETS[Theme.motionStyle].os`.
  - If `Theme.motionStyle` is hidden (`test`), the OS row shows no selection and the Version row is hidden.

- [ ] **Step 2: Append to the appearance entry's `keys`:** `animation style motion hyperos ios coloros originos oneui one ui version`.

- [ ] **Step 3: Add the IPC function** in `shell.qml`: `function motion(id: string): string`.
  - Empty `id`: return `"<current> | " + Object.keys(M.PRESETS).join(" ")`.
  - Known id: set `Config.o.motionStyle = id` and return the id.
  - Otherwise: return `"unknown: " + id`, changing nothing.

- [ ] **Step 4: Verify live.**
  - Open Settings → Appearance (`ipc call aqua settings appearance`) and grim it: rows visible, HyperOS / 4 selected.
  - `ipc call aqua motion` lists `hyperos-4 test`.
  - `ipc call aqua motion bogus` returns unknown and settings.json is unchanged.

- [ ] **Step 5: Commit + push** (`feat(motion): Animation style picker and motion IPC`)

---

### Task 8: Prove the wiring, then remove the test preset

**Files:**
- Modify: `services/motion.js` (delete `test` preset), `tests/tst_motion.qml` (repoint the `test`-preset tests to a fixture preset injected and removed inside the test file)

- [ ] **Step 1: Run `ipc call aqua motion test`, then check:**
  - Every converted surface now moves slowly and bouncily: panels, notifications, CC tiles, island, Mission Control, toggles, sliders, colours, wallpaper parallax.
  - `hyprctl animations` shows `aquaM_*` curves on all 13 leaves, and a new window pops in bouncily.
  - Switching back with `motion hyperos-4` restores hyprland.lua's curves (`hyprctl animations` shows `hyperBounce` etc.).
  - Switch presets while Control Center is open: the panel stays usable and the next open uses the new motion.
  - Anything that didn't change is a missed site: fix it in place, then re-run Task 5/6's audit.

- [ ] **Step 2: Do burst-compare `hyperos-4` against the pre-phase commit (`c4ec598`)** for a CC open, a notification, an island expand, and a window open. Expect them to match.

- [ ] **Step 3: Delete the `test` preset** and move its tests onto an in-test fixture (`PRESETS.__fixture = …` in `initTestCase`, deleted in `cleanupTestCase`). Run all tests, expect PASS (`tst_motion`, `tst_hyprsync`, and the rest of `tests/` as before).

- [ ] **Step 4: Restart Aqua.** The log is clean, and `motion` lists only `hyperos-4`.

- [ ] **Step 5: Update the memory note** (`~/.claude/projects/-home-myth/memory/aqua-quickshell-shell.md`): motion presets live in `services/motion.js`, roles in `Theme.m`, `RoleAnim`/`RoleColor`, `ipc call aqua motion <id>`.

- [ ] **Step 6: Commit + push** (`feat(motion): phase 1 done; remove test preset`)

# Motion Presets Phase 2 (open/close fix, HyperOS 2/3/4, iOS 15/18/27) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Panels animate open with the open motion and close with the close motion. HyperOS 2/3/4 and iOS 15/18/27 ship as real presets. Aqua's old motion stays selectable as "Aqua · Classic".

**Architecture:** Same engine as Phase 1 (`services/motion.js` PRESETS → `Theme.m` → RoleAnim/RoleColor/SpringValue + Hyprland Lua). Toggling Behaviors read their direction from `Behavior.targetValue`. Per-site HyperOS 4 durations become "Aqua Classic" durations (`base`).

**Tech Stack:** Quickshell/QML (Qt 6.12), `.pragma library` JS, Hyprland Lua, qmltestrunner.

**Spec:** `docs/specs/2026-12-12-motion-presets-design.md`; values in `docs/research/2026-12-12-motion-hyperos-ios.md`.

## Global Constraints
- Role values are exactly those in the research doc, unrounded.
- Spring roles use `{ spring: { response, ratio } }`, beziers use `{ bezier: [...], ms }`, and every preset has `hypr: {}`. The exception is `aqua-classic`: Qt easings, `hypr: null`.
- Default preset id stays `hyperos-4`. myth's settings already hold `hyperos-4`, so their motion moves to the real HyperOS 4 values. That is the intended change; the old feel is `aqua-classic`.
- `aqua-classic` reproduces the Phase 1 HyperOS 4 numbers exactly. The Phase 1 identity test moves to it.
- Spring settle threshold: 0.5 % of travel (spec), velocity < 0.05.
- Commit and push after every task.

## Review Focus
1. **Toggle direction:** every `x.open ? "open" : "close"` Behavior must use `targetValue`. Grep audit in Task 1.
2. **Presets that share values:** HyperOS 3 and 4 must say so in `sources`. Pinned by `test_identicalPresetsDeclared`.
3. **Spring fades:** no role `fade`/`fadeOut` may be a spring (early hide). Pinned by `test_fadesAreNotSprings`.
4. **Mistyped role:** RoleAnim/RoleColor warn on an unknown role and fall back to their own default.
5. **Hyprland:** every new preset emits Lua for all 13 leaves. Pinned by extending `test_hyprLuaTest` over all presets with `hypr`.

---

### Task 1: Open/close direction from `Behavior.targetValue`
**Files:** `widgets/AnimatedPanel.qml`, `modules/menu/About.qml`, `modules/launcher/Launcher.qml`, `modules/menu/ConfirmDialog.qml`, `modules/claude/ClaudePanel.qml`, `modules/dock/Dock.qml`; Test: `tests/tst_behaviordirection.qml`
- [ ] Add `tests/tst_behaviordirection.qml`. It pins the Qt behaviour: an animation whose duration binds to the Behavior's `targetValue` sees the new direction on every toggle (101/909/101/909). The `open` binding lags (101/101/909/101). Run it: PASS. It documents the quirk the fix relies on.
- [ ] Give each toggling Behavior an id. Its RoleAnim derives `role`, `ms`, `speedScaled` and `overshootOverride` from `id.targetValue`:
  - scale/opacity: `=== 1` means opening
  - slide x / dock y: `=== 0` means opening
  - ClaudePanel height: `> 0` means opening
- [ ] Audit: `grep -rn '\.open ?\|\.shown ?' --include=*.qml modules widgets | grep -i "role"` returns nothing.
- [ ] Restart, toggle Control Center 4× with bursts. Every open shows the pop and every close the shrink.
- [ ] Commit + push.

### Task 2: Engine updates (Aqua Classic, base, settle, warnings)
**Files:** `services/motion.js`, `widgets/RoleAnim.qml`, `widgets/RoleColor.qml`, `tests/tst_motion.qml`
- [ ] Tests first:
  - `test_h4Identity` → `test_classicIdentity` (id `aqua-classic`)
  - `test_catalog` expects aqua first: `{os:"aqua", label:"Aqua", versions:[{id:"aqua-classic", label:"Classic"}]}`, then `hyperos`
  - `test_baseIsClassic`
  - `test_stepEnds` uses 0.005
  - `test_fadesAreNotSprings`
- [ ] Implement:
  - Rename the Phase 1 `hyperos-4` table to `aqua-classic` (os `aqua`, osLabel `Aqua`, version `Classic`). `OS_ORDER` starts with `aqua`.
  - `base` reads from `aqua-classic`.
  - `catalog` sorts numeric versions; non-numeric labels go first.
  - `settleTime` uses 0.005 / 0.05.
  - RoleAnim/RoleColor `console.warn("RoleAnim: unknown role", role)` and fall back to their default role.
  - `hyprLua` skips presets with qt roles, as a guard (review minor).
- [ ] Run the suite: PASS. Commit + push.

### Task 3: HyperOS 2, 3, 4
**Files:** `services/motion.js`, `tests/tst_motion.qml`
- [ ] Tests first:
  - `test_hyperosValues`: spot-check `hyperos-2.open` = spring (0.9, 2π/√438.6), `hyperos-3.close` = spring (0.95, 0.2), `hyperos-2.close` = bezier [1/3, 1, 2/3, 1] at 200 ms, popFrom 0.8 / 0.85 / 0.85.
  - `test_identicalPresetsDeclared`: any two presets with deep-equal roles and popFrom must each have a source containing "same values as".
  - `test_hyprLuaAllPresets`.
- [ ] Add the three presets from the research table, with sources. Run: PASS. Commit + push.

### Task 4: iOS 15, 18, 27
**Files:** `services/motion.js`, `tests/tst_motion.qml`
- [ ] Tests first:
  - `test_iosValues`: `ios-27.open` = spring (0.7, 0.5), `ios-15.open` = (0.825, 0.55), `ios-18.move` = (1.0, 0.5), `ios-15.fade` = bezier (0.42, 0, 0.58, 1) at 250 ms.
  - `test_catalog` gains the iOS entry with versions 15, 18, 27.
- [ ] Add the presets with sources ("tuned (role mapping)" where the research doc says so). Run: PASS. Commit + push.

### Task 5: Live check, docs, memory
- [ ] For each of the 7 presets, switch via IPC:
  - Shell log clean and one instance.
  - `hyprctl animations` shows `aquaM_*` (none for `aqua-classic`).
  - CC open/close bursts show the expected character: HyperOS 2 pop from 0.8, iOS 27 visible bounce, iOS 15 near-critically damped.
- [ ] Settings → Appearance shows Aqua · HyperOS · iOS with versions; screenshot.
- [ ] README: list the presets. Memory note: aqua-classic = old feel.
- [ ] Leave myth on `hyperos-4` (their setting). Commit + push.

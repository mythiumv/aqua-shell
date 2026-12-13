# Signature moves: lists (rubber band) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** On the iOS styles, Aqua's scrolling lists stretch past their ends and spring back like a
`UIScrollView`.

**Architecture:** Pure maths in `services/moves.js` (formula, spring step, wheel and fling
handling as state → state functions). One widget, `widgets/RubberBand.qml`, sits on top of a
Flickable, takes wheel events only when the list is at an end (or already stretched), and moves
the Flickable's `contentItem` with a `Translate`. Every list opts in with one line.

**Tech Stack:** Quickshell 0.3.2 / Qt 6.12 QML, qmltestrunner offscreen.

**Spec:** `docs/specs/2026-12-12-signature-moves-design.md` (catalog row `rubberBand`), research
`docs/research/2026-12-13-moves-lists.md`.

## Global Constraints
- Params come from `Theme.move("rubberBand")`; null (switch off, non-iOS, Aqua Classic) = the list
  behaves exactly as today, including its own `boundsBehavior`.
- Interruptible: scrolling again mid-spring continues from the current stretch and velocity.
- Respect Speed / Extra smooth / Over-exaggerated through `_scaleMoves` (spring only).
- Never block clicks or hover on list rows.

## Review Focus
1. A mouse wheel scrolled into an end: the list must bounce (flick absorption) and not jitter.
2. Reversing direction while stretched: the stretch goes back first, then the list scrolls.
3. Lists shorter than their view (both ends at once): stretch either way, no scroll.
4. Content changing while stretched (new notification, Claude streaming): no jump, no stuck offset.
5. Switching style while stretched: the list returns to 0 and its original `boundsBehavior`.

---

### Task 1: rubberBand in the presets
**Files:** `services/motion.js`, `tests/tst_motion.qml`
- [ ] Test `test_rubberBandValues`: `resolve("ios-18").moves.rubberBand` has coeff 0.55,
      spring (0.575, 1), notchPeakPx 18, maxPeak 0.12; ios-15 and ios-27 inherit; hyperos-4,
      oneui-9.5, coloros-17, originos-7, aqua-classic have none. Speed 2 doubles the response.
- [ ] Run, watch it fail. Add `"rubberBand"` to `MOVES` and the params to ios-18. Run, pass. Commit.

### Task 2: rubber-band maths
**Files:** `services/moves.js`, `tests/tst_moves.qml`
**Produces:** `rubber(x, d, c)`, `rubberInv(y, d, c)`, `bandPeakV(peakPx, b)`,
`bandStep(st, dt, b)`, `bandWheel(st, ev, b)`, `bandAbsorb(st, vy, span, b)`.
State `st = { s, v, raw, held }` (s signed px: + = past the top; v px/s). Wheel event
`ev = { dy, pixel, atTop, atEnd, span }` (dy > 0 = towards the top, like Qt's deltas).
- [ ] Tests: `test_rubberFormula` (rubber(201,600,.55) ≈ 92.82, < d always, inverse round-trips),
      `test_bandSpringReturns` (critically damped from 50 px: never crosses 0, < 0.5 px by 1 s),
      `test_bandPeakFromNotch` (one notch from rest peaks at notchPeakPx ±1),
      `test_touchpadStretch` (pixel dy at the top stretches by rubber(), held; dy 0 releases),
      `test_wheelDeclinedMidList` (not at an end and s = 0 → not accepted, state unchanged),
      `test_reverseWhileStretched` (stretched at the top, wheel down → accepted, pulls back),
      `test_shortListBothEnds`, `test_absorbCapped` (huge fling peaks ≤ maxPeak·span),
      `test_touchpadResumesMidSpring` (raw re-derived from s with rubberInv).
- [ ] Run, fail; implement; run, pass; commit.

### Task 3: RubberBand widget on every list
**Files:** create `widgets/RubberBand.qml`; one line each in `modules/launcher/Launcher.qml`,
`modules/notifications/NotificationCenter.qml`, `modules/settings/SettingsWindow.qml` (sidebar and
page), `modules/claude/MessageList.qml`, `modules/claude/Sidebar.qml`; README bullet.
- `RubberBand { flick: <list> }`: MouseArea, `parent: flick`, fills it, top z,
  `acceptedButtons: Qt.NoButton`, enabled only when the move is on and the list is interactive;
  `onWheel` → `bandWheel`, `accepted` from its result; a FrameAnimation runs `bandStep` while
  not held and moving; a 120 ms idle timer releases a touchpad stretch; edge hits while the
  Flickable is moving call `bandAbsorb` with the last vertical velocity (≤ 80 ms old).
  On: `boundsBehavior = StopAtBounds` (saved and restored when off). Move off mid-stretch → s = 0.
- [ ] Live: style ios-27, wheel into each list's ends with a uinput wheel device; burst-grab the
      bounce; switch to hyperos-4 and check plain scrolling. Suite green. Commit, push.

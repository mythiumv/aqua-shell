# Signature moves, island phase: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The Dynamic Island moves like each phone's island: iOS and OriginOS grow in place with a
blurred content crossfade; HyperOS 3/4 and One UI 9.5 open the expanded player as a separate card
under the pill.

**Architecture:** Same move library as the CC phase. Two moves join `MOVES` in `services/motion.js`
(`islandMorph`, `islandSplit`), with values from the research doc. Pure, headless-tested maths in
`services/moves.js`; `modules/island/Island.qml` reads `Theme.move(...)` and binds to it. One clock
per island drives content poses (like the CC cascade).

**Tech Stack:** Quickshell 0.3 / Qt 6.12 QML, qmltestrunner (offscreen).

**Spec:** `docs/specs/2026-12-12-signature-moves-design.md` (island phase). Research:
`docs/research/2026-12-12-moves-island.md`.

## Global Constraints
- Aqua Classic and Signature moves off: the island looks and moves exactly as today.
- Fun → Liquid island on: no island moves (the goo shader owns the body and its jelly).
- Every move interruptible: a mode change mid-move starts from the current pose.
- Move springs come from `resolve()` already speed-scaled: never rescale them again.
- Commit and push after every task (user's standing rule).

## Review Focus
1. Mode changes in quick succession (OSD during a player open, a notification peek during a
   collapse): content never left blurred, faded or scaled; the card never left on screen.
2. islandSplit with the island's input mask: the card is clickable and hoverable (hover keeps it
   open, leaving collapses it, as today); nothing else on the bar loses input.
3. The bar's cut-out follows `pillItem`: with the split, the pill returns to idle size, so the
   cut-out must follow the pill, not the card.
4. Lyrics on (`islandLyrics`) make the player taller: the card fits inside the island window.
5. Over-exaggerated and Animation speed still apply (ratio and time scaled once).

---

### Task 1: Island moves in the presets
**Files:** Modify `services/motion.js` (MOVES, preset `moves`), `tests/tst_motion.qml`, spec catalog row.
**Interfaces:** Produces `Theme.move("islandMorph")` → `{spring:{response,ratio,stiffness,damping}, outMs, outScale, inStartMs, inMs, inScale, blurPx}`; `Theme.move("islandSplit")` → `{spring, gap, pillOutDelayMs, pillOutMs, inStartMs, inMs, blurPx}`.
- [ ] Test `test_islandMovesValues`: ios-18 islandMorph spring (0.4, 0.86), outMs 100, inStartMs 100, inMs 130, blurPx 8; ios-27 inherits it; ios-15 has none; originos-6 spring (0.2, 1), outMs 40; originos-5/7 inherit; hyperos-3 islandSplit spring (0.24, 0.95), gap 6, pillOutDelayMs 170, pillOutMs 200; hyperos-4 inherits; hyperos-2 none; oneui-9.5 islandSplit spring (0.28, 1), pillOutDelayMs 0, pillOutMs 33, inStartMs 130, blurPx 0; oneui-8 none; coloros-17 none.
- [ ] Run → FAIL. Implement. Run → PASS. `test_moveIdsKnown` still passes. Commit + push.

### Task 2: Island move maths
**Files:** Modify `services/moves.js`, `tests/tst_moves.qml`.
**Interfaces:** `contentPose(shown, t, c, from)` → `{opacity, scale, blur, done}` (t ms since `shown` last changed, `from` = pose then; `c` = islandMorph or islandSplit params; shown: in after `inStartMs` over `inMs` from `inScale`/`blurPx`; hidden: out after `pillOutDelayMs ?? 0` over `outMs ?? pillOutMs` to `outScale ?? 1`, blurring); `contentDoneAt(c)` ms; `splitCard(pill, rest, p, gap)` → `{x, y, w, h}` (p 0 = the pill's rect, p 1 = rest rect whose top sits `gap` below the pill).
- [ ] Tests: `test_contentInWaitsThenSharpens` (iOS: t 50 → opacity 0; t 230 → opacity 1, blur 0, scale 1), `test_contentOutBlursAndGrows` (iOS out t 50: 0 < opacity < 1, blur > 0, scale > 1), `test_contentReverseFromPose`, `test_contentOffIsPlain` (c null → shown ? rest : hidden, done), `test_splitCardEnds` (p 0 = pill rect, p 1 = rest, w/h ≥ 1).
- [ ] RED → implement → GREEN. Commit + push.

### Task 3: islandMorph in the island
**Files:** Modify `modules/island/Island.qml`, `widgets/SpringValue.qml` (`raw` flag: stiffness/damping used as given).
- [ ] With islandMorph on: pill W/H springs use the move spring (raw); each content layer's opacity/scale/blur come from `contentPose` via a per-layer helper (`widgets/IslandPose.qml`, pattern of `CascadePose`), driven by one island clock started on `mode` change and stopped after `contentDoneAt`. Off: today's bindings and Behaviors unchanged.
- [ ] Live: ios-27 and originos-6 bursts of idle → media → player → idle and an OSD (volume) mid-open; aqua-classic burst unchanged. Clean log. Commit + push.

### Task 4: islandSplit in the island
**Files:** Modify `modules/island/Island.qml`.
- [ ] With islandSplit on and mode "player": the pill targets the idle size; a black card (same look as the pill) grows by `splitCard` on the move spring from the pill's rect to the player rect `gap` below; the player content is parented to the card and fades in by `contentPose`; the pill's media content fades out after `pillOutDelayMs`. Mask covers pill + card; hover/tap handlers on the card behave like the expanded pill's. Collapse plays it backwards.
- [ ] Live: hyperos-4 and oneui-9.5 bursts (open via IPC `island`, collapse); lyrics on and off; Review Focus 1–4. Commit + push.

### Task 5: Live pass, docs, review
- [ ] All 18 presets: island burst each; moves off = today; Classic unchanged; Liquid island on = today.
- [ ] README bullet, memory note, review package, fresh reviewer (opus), one fix pass, delete workspace.

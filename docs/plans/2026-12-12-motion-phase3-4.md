# Motion presets Phases 3–4 (ColorOS, OriginOS, One UI) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans.

**Goal:** Add ColorOS 15/16/17, OriginOS 5/6/7 and One UI 5/6/7/8/9.5 motion presets.

**Architecture:** Data only: new `PRESETS` entries in `services/motion.js`, built by small
per-OS helpers, with values from `docs/research/2026-12-12-motion-coloros-originos-oneui.md`.
The engine, roles, picker, Hyprland output and held fadeOut are unchanged.

**Spec:** `docs/specs/2026-12-12-motion-presets-design.md` (Phases 3–4 section).

## Global Constraints
- Values copied exactly from the research doc tables; springs `{response, ratio}`.
- Presets with identical motion say "same values as <id>" in `sources` (One UI 5/6/7/9.5 → oneui-8, ColorOS 16 → coloros-15).
- OriginOS presets carry a source line starting "tuned:" (vivo publishes no values).
- fade / fadeOut are never springs; every preset has `hypr: {}`.

## Review Focus
1. One UI's bezier-only roles under Over-exaggerated: stretched roles fall back to Qt OutBack; must still play.
2. One UI open 350 ms vs close 200 ms: held fadeOut must span the close (already pinned by test_fadeOutHeldUntilCloseEnds over every preset).
3. Picker: 6 OS buttons and One UI's 5 versions must fit their rows (screenshot).
4. "9.5" sorts after "8" (numeric).

### Task 1: ColorOS presets
- [ ] Test `test_colorosValues`: coloros-17 open `{response:0.3, ratio:0.75}`, close `{0.2, 0.84}`, move `{0.35, 0.85}`; coloros-15 open bezier `[0.3,0,0.1,1]` ms 250, close `[0.3,0,1,1]` 150; popFrom 0.8 for all three; catalog coloros versions `["15","16","17"]`. Run → FAIL.
- [ ] Add presets per research doc. Run suite → OK. Commit + push.

### Task 2: One UI presets
- [ ] Test `test_oneuiValues`: oneui-8 open bezier `[0.22,0.25,0,1]` 350, close `[0.33,0,0.67,1]` 200, page `[0.22,0.5,0,1]` 450, press `[0,0,1,1]` 100; versions `["5","6","7","8","9.5"]`; every non-8 One UI preset's roles deep-equal oneui-8's. Run → FAIL.
- [ ] Add presets. Suite → OK. Commit + push.

### Task 3: OriginOS presets
- [ ] Test `test_originosTuned`: originos-5/6/7 open ratios 0.9/0.8/0.72, each `sources[0]` starts "tuned:"; catalog OS order `["aqua","hyperos","ios","coloros","originos","oneui"]`. Run → FAIL.
- [ ] Add presets. Suite → OK. Commit + push.

### Task 4: Live check + docs
- [ ] Restart; switch through all 11 new presets via IPC: one instance, clean log, `aquaM_open` curves in `hyprctl animations`; CC burst on coloros-17, oneui-8, originos-7; Over-exaggerated + oneui-8 CC open plays.
- [ ] Settings picker screenshot (all OS buttons fit). README list + memory. Commit + push; final fresh review.

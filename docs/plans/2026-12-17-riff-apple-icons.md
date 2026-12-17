# Apple-style icons Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans. Steps use `- [ ]`.

**Goal:** Framework7 (iOS-style) icons on Riff's main buttons via the Aqua Glass plugin. **Spec:** `docs/specs/2026-12-17-riff-apple-icons-design.md`

## Review Focus
- Riff redraws a button's svg (icon pack re-apply) → ours comes back, no observer loop. → `test_reappliesAfterRiffRedraw`.
- Plugin stop → every svg back to Riff's markup and attributes. → `test_iconsRestored`.
- Button missing → skipped, no throw. → `test_missingIconTargetSkipped`.

### Task 1: icon swap in the plugin + tests
**Files:** `extras/riff-aqua-glass.js`, `tests/tst_riffglass.qml`; generated table from the downloaded package via a scratchpad script.
- [ ] Failing tests: `test_iconsApplied` (target svg gets viewBox "0 0 56 56", `data-aqua-icon`, path markup), `test_iconsRestored`, `test_reappliesAfterRiffRedraw`, `test_missingIconTargetSkipped`, `test_activeStateHasFillGroup` (heart svg contains `aq-o` and `aq-f`).
- [ ] Implement `ICONS` table + `applyIcons()/restoreIcons()` + per-svg observer guarded by `data-aqua-icon`.
- [ ] Suites pass; commit + push.

### Task 2: theme CSS for active states + live check
- [ ] `.aq-f {display:none}`, `.active > svg .aq-f {display:inline}`, `.active > svg .aq-o {display:none}`.
- [ ] Install, restart Riff (debug port), screenshots: pill, sidebar, top bar; like toggled → filled heart; Ctrl+Shift+R not re-run (already verified restore path), plugin-stop restore verified via tests.
- [ ] README line, memory, restart Riff normally; commit + push.

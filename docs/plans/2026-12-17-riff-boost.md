# Riff Boost Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Riff plugin that lifts Reverb, Distortion, Echo and Volume gain to 400%.

**Architecture:** One plugin file run by Riff's loader as `new Function('Riff', 'plugin', code)` in the renderer, so `window`, `document` and `window.audioEngine` are globals. It edits slider `max` attributes, re-syncs boosted values, wraps `audioEngine.applySettings`, and undoes all of it in `stop()`.

**Tech Stack:** Plain JS (Riff 0.8.2 / Electron renderer); tests in QML TestCase run by Qt 6 qmltestrunner.

**Spec:** `docs/specs/2026-12-17-riff-boost-design.md`

## Global Constraints

- Boost cap: 400 for `#slider-reverb`, `#slider-distortion`, `#slider-echo`, `#slider-gain`.
- Original caps to restore on stop: reverb/distortion/echo 100, gain 200.
- Settings live in `window.state.audioSettings` (`reverb`, `distortion`, `echo` in %, `volume` as a factor: gain% / 100).
- Header block like `extras/riff-aqua-lyrics.js` (`@name Aqua Boost`, `@author myth`, `@version 1.0.0`, `@description`).
- Plugin must `return { stop() {…} }`.

## Review Focus

- A setting saved above the old cap (e.g. reverb 300) shows as 300 after Riff restarts, not 100. → `test_resyncsSavedBoost`.
- Distortion 400 never leaves `dryGain` negative. → `test_dryGainClamped`.
- Settings at or below the cap are not touched on load (no preset reset, no extra `input` events). → `test_leavesNormalValuesAlone`.
- Disabling the plugin leaves no value above the original caps and restores `applySettings`. → `test_stopRestores`.
- A slider missing from the DOM (Riff update renamed it) doesn't throw. → `test_missingSliderIsSkipped`.

---

### Task 1: Plugin + tests

**Files:**
- Create: `extras/riff-aqua-boost.js`
- Create: `tests/tst_riffboost.qml`

**Interfaces:**
- Produces: plugin file returning `{ stop(): void }`. Test harness `load(settings, opts)` builds fakes: `document.getElementById(id)` returning slider objects `{ id, max, value, events: [], dispatchEvent(e) }` (`value` and `max` as strings, as in the DOM); `window.state.audioSettings`; `window.audioEngine = { dryGain: { gain: { value } }, audioSettings, applySettings(el) }` whose fake `applySettings` sets `dryGain.gain.value = 1 - distortion/100*0.4` like Riff. Plugin is run with `new Function("Riff", "plugin", "window", "document", "Event", code)`.

- [ ] **Step 1: Write the failing tests** in `tests/tst_riffboost.qml`:
  - `test_raisesCaps`: after load, all four sliders have `max === "400"`.
  - `test_resyncsSavedBoost`: settings `{ reverb: 300, volume: 3.5 }`, reverb slider value "100", gain slider value "200" (clipped by Riff) → after load reverb slider `value === "300"`, gain `value === "350"`, and each got exactly one `input` event.
  - `test_leavesNormalValuesAlone`: settings `{ reverb: 40, distortion: 0, echo: 100, volume: 1 }` → no slider got any event.
  - `test_dryGainClamped`: settings distortion 400, call `window.audioEngine.applySettings({})` → `dryGain.gain.value === 0`; with distortion 50 → `0.8`.
  - `test_stopRestores`: settings `{ reverb: 300, volume: 4 }`, load, `stop()` → maxes back to "100"/"200", `audioSettings.reverb === 100`, `audioSettings.volume === 2`, sliders got an `input` event, and `window.audioEngine.applySettings` is the original function.
  - `test_missingSliderIsSkipped`: `getElementById("slider-echo")` returns null → load and stop don't throw; other sliders still get max "400".

- [ ] **Step 2: Run, expect failure**

Run: `QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_riffboost.qml`
Expected: FAIL (plugin file missing / empty response).

- [ ] **Step 3: Implement `extras/riff-aqua-boost.js`**

Table of `{ id, key, cap, scale }` (`scale` 100 for gain/`volume`, 1 otherwise). Load: remember each slider's old `max`, set `"400"`; if `setting × scale > cap`, set `slider.value = String(Math.round(setting × scale))` and `dispatchEvent(new Event('input', { bubbles: true }))` (Riff's handler re-reads the value, applies, persists and redraws). Wrap `audioEngine.applySettings`: call the original, then `if (this.dryGain && this.dryGain.gain.value < 0) this.dryGain.gain.value = 0`. Stop: restore `applySettings`, restore each `max`, and for values above the cap set the slider to the cap and dispatch `input`.

- [ ] **Step 4: Run, expect pass** (same command). Also run `tests/tst_riffplugin.qml` to confirm nothing else broke.

- [ ] **Step 5: Commit + push**

```bash
git add extras/riff-aqua-boost.js tests/tst_riffboost.qml docs/specs/2026-12-17-riff-boost-design.md docs/plans/2026-12-17-riff-boost.md
git commit -m "Riff Boost plugin: effects and gain up to 400%"
git push
```

### Task 2: Install and verify live in Riff

**Files:** none in the repo (installs to `~/.cache/devsize/plugins/aqua-boost.js`, enables it in `~/.cache/devsize/plugins/plugins.json`).

- [ ] **Step 1:** If Riff is running, ask myth before restarting it. Copy the plugin and add `"aqua-boost.js": true` to `enabled` in `plugins.json` (keep `aqua-lyrics.js`).
- [ ] **Step 2:** Start Riff with `--remote-debugging-port=9233` (localhost only) and, through a small stdlib-only CDP client in the scratchpad, evaluate: `document.getElementById('slider-reverb').max` → `"400"`; set reverb to 300 via the slider + `input` event → `state.audioSettings.reverb === 300` and `JSON.parse(localStorage.riff_audio_settings).reverb === 300`.
- [ ] **Step 3:** Restart Riff, evaluate again: slider value `"300"`. Then reset reverb to its earlier value so myth's settings are unchanged.
- [ ] **Step 4:** Update the README's Riff section (if it lists plugins) and the memory note.

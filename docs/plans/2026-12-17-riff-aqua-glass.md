# Riff Aqua Glass Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Liquid-Glass-lite Riff theme with a floating player pill, plus a layout plugin that swaps the Audio editor and Audio presets buttons, and distortion in steps of 5.

**Architecture:** `extras/riff-aqua-glass.css` (theme, added via Riff → Custom themes) holds the whole look. `extras/riff-aqua-glass.js` (Riff plugin) moves two buttons, adds an SVG lens filter and the `aqua-glass` class on `<html>`; CSS that depends on the swap or the lens is scoped under `html.aqua-glass`. `extras/riff-aqua-boost.js` gets the distortion step.

**Tech Stack:** CSS for Chromium 146 (Electron), plain JS plugin (`new Function('Riff','plugin', code)`), QML TestCase via Qt 6 qmltestrunner, live checks through Riff's DevTools port (stdlib CDP client) and `grim`.

**Spec:** `docs/specs/2026-12-17-riff-aqua-glass-design.md`

## Global Constraints

- Riff 0.8.2. Color tokens need `!important` (Riff sets them inline).
- Palette = `extras/riff-aqua.css` tokens (accent `#0a84ff`, Apple dark surfaces, Adwaita Sans); `riff-aqua.css` itself is unchanged.
- Blur only on containers (sidebar, top bar, section cards, panels, player); rows/tiles get a translucent fill only.
- Lens (`backdrop-filter: url(#aqua-lens)`) only on `#playbar` and `#btn-play-pause`, only under `html.aqua-glass`.
- Plugins header like `extras/riff-aqua-lyrics.js`; plugin returns `{ stop() }` that undoes everything.
- Background comes from Riff's own background setting; theme adds only a subtle Aqua-blue gradient fallback.

## Review Focus

- Mini sidebar toggled while the plugin runs (`body.mini` added/removed): the Audio button must follow (player in mini, sidebar otherwise). → `test_miniSidebarKeepsAudioInPlayer`.
- Plugin stopped and started again (Riff re-enabling it): no duplicate SVG, buttons not moved twice. → `test_restartIsClean`.
- Sidebar bar or anchor missing (Riff update): plugin leaves buttons in place, still adds the class, doesn't throw. → `test_missingTargetsSkipSwap`.
- Theme without the plugin: player gets frosted glass, no broken `url(#aqua-lens)` (live check in Task 4).
- Text contrast over bright album art: track titles and list text stay readable (live screenshot check in Task 4 with a bright cover).

---

### Task 1: Distortion in steps of 5 (Riff Boost)

**Files:** Modify `extras/riff-aqua-boost.js`; Test `tests/tst_riffboost.qml`.

**Interfaces:** Fake sliders in `tst_riffboost.qml` gain a `step` string property (default `"1"`).

- [ ] **Step 1: Failing test** `test_distortionStepsOfFive`: after load `slider-distortion.step === "5"`, other sliders `"1"`; after `stop()` distortion step `"1"`.
- [ ] **Step 2: Run** `QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_riffboost.qml` → FAIL on that test only.
- [ ] **Step 3: Implement**: `SLIDERS` entry for distortion gets `step: '5'`; load remembers old `step` and sets it; stop restores it. Bump `@version` to 1.1.0.
- [ ] **Step 4: Run** same command → all pass.
- [ ] **Step 5: Commit + push** "Riff Boost: distortion in steps of 5".

### Task 2: Layout plugin

**Files:** Create `extras/riff-aqua-glass.js`, `tests/tst_riffglass.qml`.

**Interfaces:**
- Produces: plugin returning `{ stop() }`; `html.aqua-glass` class; `<svg id="aqua-lens-defs">` containing `<filter id="aqua-lens">`; `html.aqua-glass-mini` while the Audio button is kept in the player because of `body.mini` (CSS uses it to place the editor bottom-right).
- Test harness: a minimal fake DOM (nodes with `id`, `parentNode`, `children`, `insertBefore`, `appendChild`, `remove`, `classList`), `document.getElementById`, `document.querySelector('.audio-btn-anchor')`, `document.documentElement`, `document.body`, `document.createElementNS`, and a fake `MutationObserver` whose callback the test triggers. Plugin run as `new Function("Riff","plugin","window","document","MutationObserver", code)`.

- [ ] **Step 1: Failing tests** in `tests/tst_riffglass.qml`:
  - `test_swapsButtons`: after load `btn-open-settings.parentNode === sb-bottom-icon-bar` and it sits right after `btn-sb-settings`; `btn-sb-presets.parentNode === audio-btn-anchor`.
  - `test_addsClassAndLens`: `documentElement.classList` has `aqua-glass`; `getElementById("aqua-lens-defs")` exists.
  - `test_stopRestores`: after `stop()` both buttons are back with their original parent and next sibling; class and SVG gone; observer disconnected.
  - `test_miniSidebarKeepsAudioInPlayer`: `body.mini` set at load → Audio button stays in the anchor and `aqua-glass-mini` is set, presets still moves; removing `mini` + observer callback → Audio moves to the sidebar and the class goes; adding it again → back to the player.
  - `test_restartIsClean`: load, stop, load → one `aqua-lens-defs`, buttons in swapped places once.
  - `test_missingTargetsSkipSwap`: no `sb-bottom-icon-bar` → no throw, buttons unmoved, `aqua-glass` still set.
- [ ] **Step 2: Run** `QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_riffglass.qml` → FAIL (file missing).
- [ ] **Step 3: Implement** `extras/riff-aqua-glass.js`: record original parent + next sibling per button before moving; `place()` puts the Audio button in the sidebar unless `body.classList.contains('mini')`; a `MutationObserver` on `body` attributes (`class`) re-runs `place()`. The lens: SVG `filter` with an `feImage` (inline data-URI displacement map: neutral gray center, red/green gradients near the edges) → `feDisplacementMap` (`scale` ~ 40, `xChannelSelector="R" yChannelSelector="G"`), `filterUnits="objectBoundingBox"`, width/height 0, `position:absolute`.
- [ ] **Step 4: Run** → all pass; also `tests/tst_riffboost.qml` and `tests/tst_riffplugin.qml`.
- [ ] **Step 5: Commit + push** "Riff Aqua Glass layout plugin".

### Task 3: Theme CSS

**Files:** Create `extras/riff-aqua-glass.css`.

No unit test (pure CSS); verified live in Task 4. Selectors are found live via the CDP client (`document.querySelector(...)`, `getComputedStyle`) on the running Riff, not guessed.

- [ ] **Step 1:** Header (`@name Aqua Glass`, `@author myth`, `@description`), the Aqua palette tokens copied from `riff-aqua.css`, glass tokens (`--aqua-glass-fill`, `--aqua-glass-blur`, `--aqua-glass-edge`, `--aqua-glass-shadow`, radii), and the fallback gradient on the app background (under Riff's background layer).
- [ ] **Step 2:** Floating pill: `#playbar` fixed/absolute, centered under the main content, gap ~12px from the bottom, fully rounded, glass; frosted by default, `html.aqua-glass #playbar` and `#btn-play-pause` add `url(#aqua-lens)` before the blur. Main content gets bottom padding so the last rows aren't hidden behind the pill.
- [ ] **Step 3:** Glass on the sidebar, top bar (search field + nav buttons), section cards, panels/menus/modals; rows/tiles translucent fill + hover tint only; pill-shaped buttons.
- [ ] **Step 4:** `html.aqua-glass .audio-menu-card.connected-editor`: bottom-left above `#sb-bottom-icon-bar`, `right: auto`, full radius, `::before/::after { display: none }`, glass. `html.aqua-glass.aqua-glass-mini` variant: bottom-right above the pill. `html.aqua-glass #sb-inline-presets-sheet`: floating glass panel above the presets button's new spot in the pill.
- [ ] **Step 5: Commit + push** "Riff Aqua Glass theme".

### Task 4: Install and verify live

**Files:** none in the repo except tuning edits to the CSS; README section; memory note.

- [ ] **Step 1:** Ask myth before restarting Riff. Copy the plugin to `~/.cache/devsize/plugins/aqua-glass.js`, enable it in `plugins.json`; copy the Boost update over `aqua-boost.js`. Note myth's active Riff theme and background setting first so they can be restored.
- [ ] **Step 2:** Restart Riff with `--remote-debugging-port=9233`. Add the theme through Riff's own custom-theme storage (find the localStorage key in `modules/theme.js`), so it shows up in Settings → Custom themes like one added by hand; activate it.
- [ ] **Step 3:** Checks via CDP + `grim` screenshots: pill centered and floating; glass on sidebar/top bar/cards/panels; Audio button in the sidebar opens the editor bottom-left; presets button in the pill opens its sheet above it; toggle mini sidebar → Audio button moves to the pill; distortion slider steps 95→100→105; a long list scrolls without dropped frames (DevTools `Performance` frame timing, or `requestAnimationFrame` deltas over a programmatic scroll); theme on with plugin off → frosted pill, no errors; Ctrl+Shift+R restores normal Riff.
- [ ] **Step 4:** Tune values from the screenshots (readability over a bright cover first), commit + push each tuning pass.
- [ ] **Step 5:** README: add Aqua Glass to the Riff section; memory note; restart Riff without the debug port, leaving myth's settings as they were except the new theme and plugin turned on.

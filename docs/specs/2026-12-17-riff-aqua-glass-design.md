# Riff "Aqua Glass" theme — design

## Intent

myth wants Riff (Electron music player, 0.8.2) to look like the Aqua shell: a light Liquid Glass — rounded, blurred, translucent surfaces with soft edge highlights — applied **consistently across the whole app** (their words: "I want it to be consistent"). Reference: a community mobile theme with floating pill controls, and a desktop theme with glass cards over a wallpaper (both shown as screenshots in the conversation). Not real Liquid Glass (no per-pixel lensing everywhere); "Liquid Glass-lite".

## Goals

1. **Floating player pill.** The bottom `footer#playbar` stops being a full-width strip. It floats above the bottom edge, centered, with a gap all round and fully rounded ends, like the Aqua dock. It is narrower than the window (it keeps the left / center / right groups, so it can't be tiny); centered under the main content.
2. **Glass everywhere.** Sidebar, top bar (search field, nav buttons), section cards ("Jump back in", "Top chart", …), panels and popovers (audio editor, queue, lyrics panel, menus, modals) and buttons all use the same glass material.
3. **Edge bending on the player.** The player pill and the play/pause button bend what is behind them near their curved edges (SVG displacement filter via `backdrop-filter: url(#…)`, which Chromium supports). Everything else is frosted glass only (blur + saturation + highlight).
4. **Button swap.** `#btn-open-settings` (the Audio editor, now in the player's right group) moves into the sidebar's bottom bar `#sb-bottom-icon-bar`, right of `#btn-sb-settings` (where `#btn-sb-presets` is now). `#btn-sb-presets` (Audio presets) moves into the player, where the Audio button was (inside `.audio-btn-anchor` in `.playbar-group-audio`).
5. **Audio editor opens where its button is.** Riff's `.audio-menu-card.connected-editor` is fixed bottom-right and styled as a tab grown out of the full-width playbar (radius `24 24 0 0`, corner fillets via `::before/::after`). With the floating pill and the button in the sidebar, it becomes a floating glass panel opening bottom-left, above the sidebar's bottom bar, fully rounded, fillets hidden.
6. **Riff Boost: distortion steps of 5** (`#slider-distortion` `step = 5`: 95 → 100 → 105).

## Non-goals

- Real refraction / per-pixel lensing on every surface.
- Changing Riff's colors beyond the existing Aqua palette (`extras/riff-aqua.css`): accent `#0a84ff`, Apple dark surfaces, Adwaita Sans.
- Blurring the desktop behind Riff's window. Electron's `backdrop-filter` only sees Riff's own content; the wallpaper shows through only if Riff's window is transparent and Hyprland blurs it. Out of scope; noted for myth.

## Anti-goals (a failure even if it "works")

- Text that becomes hard to read over busy artwork.
- Scrolling that stutters because every row carries its own blur.
- The swap breaking either button (they must still open the editor / the presets sheet, show their active state, and get Riff's icon-pack SVG swaps, which Riff finds by id).
- A broken look that Ctrl+Shift+R can't rescue.

## Approaches

- A. Theme CSS + small layout plugin, frosted glass only.
- B. One plugin that injects the CSS and does the swap. Rejected: Ctrl+Shift+R doesn't cover plugin-injected styles.
- **C (picked by myth).** A, plus SVG edge bending on the player pill and the play button only.

## Design

### Files (in the Aqua repo)

- `extras/riff-aqua-glass.css` — the theme. Self-contained: includes the Aqua palette tokens (copied from `riff-aqua.css`, which stays as the plain theme), so it's added on its own via Riff → Settings → Custom themes → Add. Every Riff color token needs `!important` (Riff sets them inline from JS).
- `extras/riff-aqua-glass.js` — the layout plugin "Aqua Glass Layout": the swap, the SVG filter definition, and an `aqua-glass` class on `<html>` while it runs. Installed to `~/.cache/devsize/plugins/aqua-glass.js`.
- `extras/riff-aqua-boost.js` — add `step = "5"` for distortion (restore the old step on stop).

### Glass material (one set of tokens, used everywhere)

- Fill: a translucent tint of the surface color (about 35–55% alpha, darker for text-heavy surfaces).
- `backdrop-filter: blur(~24px) saturate(~170%)`.
- Edge: 1px inner highlight, brighter on the top edge (inset box-shadow / gradient border), soft outer shadow.
- Radii: pills fully round; cards ~22px; buttons round.
- Performance rule: blur goes on containers (sidebar, top bar, section cards, panels, player). Rows and tiles inside get only a translucent fill and a hover tint, no blur of their own.

### Edge bending (C)

- The plugin inserts a hidden `<svg>` with a filter (e.g. `#aqua-lens`: `feTurbulence`/generated displacement map → `feDisplacementMap` + blur), sized for a pill shape.
- The CSS uses `backdrop-filter: url(#aqua-lens) blur(…) saturate(…)` on `#playbar` and `#btn-play-pause`, **only under `html.aqua-glass`** (set by the plugin). Without the plugin, both fall back to the plain frosted glass.

### The swap

- On load: remember each button's original parent and next sibling; move `#btn-open-settings` to `#sb-bottom-icon-bar` after `#btn-sb-settings`, and `#btn-sb-presets` into `.audio-btn-anchor` (in place of the audio button). Move nodes (don't clone), so Riff's listeners and id lookups keep working.
- The "Try out the audio editor!" callout (`#audio-editor-callout`) stays in the anchor; it's a one-time hint and can point at the presets button without harm. Builder's call whether to hide it.
- On stop: put both back where they were and remove the `aqua-glass` class and the SVG.

### Audio editor placement

Under `html.aqua-glass` (so it only applies with the swap): `.audio-menu-card.connected-editor` → `left` aligned to the sidebar, `bottom` just above the sidebar's bottom bar, `right: auto`, full radius, `::before/::after` hidden, glass material. Riff's open/close animation classes stay.

### What shows through the glass (myth's answer)

Riff's own background setting: the blurred, drifting album-art background or a custom image the user sets in Riff. The theme doesn't ship a backdrop; it only adds a subtle Aqua-blue gradient behind everything for when neither is enabled, so the glass still reads as glass. Glass alpha is tuned against album art (busy, changes every song).

### Calls made while writing this up (mine, from Riff's source)

- **Ctrl+Shift+R** (`resetCustomStyling`, theme.js) resets custom CSS, themes **and plugins**, so the rescue also undoes the swap. No watcher needed.
- **Audio presets sheet** (`#sb-inline-presets-sheet`, lives in the sidebar): under `html.aqua-glass` it opens as a floating glass panel above its button's new spot in the player pill, the same treatment as the editor.
- **Mini sidebar** (`body.mini`) hides `#sb-bottom-icon-bar`: while `body.mini` is set, the plugin keeps `#btn-open-settings` in the player (watches `body`'s class), so the Audio button never disappears; the editor then opens bottom-right above the pill.

## Left to the builder

- Exact selectors for sidebar, top bar, section cards, rows, menus and modals (find them live via Riff's DevTools port; the extracted source is in the session scratchpad).
- Exact alpha / blur / radius values within the ranges above, tuned on screenshots of the running app.
- The displacement map's shape and strength (subtle: edges bend, center stays clear).

## Verification

- Tests (qmltestrunner, fake DOM like `tests/tst_riffboost.qml`): swap moves both buttons to the right places and back on stop; `aqua-glass` class and SVG added and removed; Boost sets distortion `step` "5" and restores it.
- Live, via Riff's DevTools port and `grim` screenshots: the pill floats and is centered; glass on sidebar, top bar, cards, panels; Audio editor opens bottom-left from the sidebar button; presets button works from the player; scrolling a long list stays smooth (check frame timing in DevTools); Ctrl+Shift+R returns Riff to normal.

# Signature moves: design

Status: design, awaiting approval (2026-12-12; backdrop and default-on decided by the user). Follows the motion presets
(`2026-12-12-motion-presets-design.md`, Phases 1–4 shipped).

## Why
The motion presets copy each OS's timing and springs. What still gives the game away is
choreography: on a real iPhone the Control Center grows out of where you touched, on ColorOS 17
its tiles cascade in row by row, on HyperOS 4 the panel morphs out of the glass. The user wants
switching to a style to make them think "yep, that's iOS". Same accuracy bar as the presets:
genuinely like the original, identical where a source allows.

## Goals
- A **move library**: each signature move built once as a reusable piece, switched on and tuned
  per preset.
- **Versions inherit**: a newer version keeps the older moves unless it replaces them
  (iOS 27 = iOS 18's moves + glass morph), like the phones do.
- Control Center first, then the island, then lists and presses, then pages and the lock screen
  (each its own phase: research → plan → build → push).
- Every move parameter tagged **exact / derived / tuned** in a research doc, like the presets.

## Non-goals
- Light effects: specular highlights, Contour Glow, Dynamic Glow, glass refraction, tilt glint.
  They belong to the visual themes step (the user agreed). The *motion* half of glass items
  (morphing) is in scope.
- Engine internals with no visible move: ColorOS 15 multi-threaded launch, OriginOS 5 kernel
  scheduling. ColorOS 16 "unified curves across apps" is already done (Hyprland window curves
  follow the preset). HyperOS 3 "decoupled open/close curves" is already done (open/close roles).
- iOS 15 "Live Text zoom focus": not a system animation; dropped unless research shows otherwise.

## Anti-goals (a failure even if it works)
- Moves that feel laggy, drop frames, or block input while they play. Every move is
  interruptible: clicking again mid-animation reverses from where it is.
- A move that breaks an existing feature (Control Center edit mode drag, the close-fade blur
  hold, Recorder waiting for the CC to close).
- Inventing a move and passing it off as the OS's. Unverified claims from the user's list get
  checked first; if a claim doesn't hold up, the user is told instead of it being built.

## Constraints
- Quickshell 0.x on Qt 6.12, Hyprland 0.57 with Lua config, layer-shell panels. Hyprland blurs
  a layer as a whole (above `ignore_alpha` 0.3); it cannot animate blur strength per frame.
  Any "progressive blur" must be faked inside Quickshell or approximated (see Left to builder).
- A panel can only draw inside its own layer window: a move that starts at the bar button needs
  the panel window to cover the button, or it starts at the window edge.
- Moves respect the existing modifiers: Animation speed, Extra smooth, Over-exaggerated.
- Aqua Classic keeps today's choreography exactly (no moves).
- A **Signature moves** switch in Settings → Appearance (default on, my call) turns all moves off
  while keeping the preset's timing.

## Approaches (picked: A)
- **A. Move library switched on per preset (picked).** One implementation per move; presets
  list moves + parameters; versions inherit. Cost: surfaces gain "if move on" branches.
- B. Separate surface files per OS. Highest fidelity, but six copies of every surface; every
  future change lands six times. Rejected.
- C. Numbers only (stagger/origin/stretch on the roles). Cheapest, but can't express unique
  moves (droplets, ripples, wiggle); every OS would feel like one OS. Rejected.

## Design
### Data
`services/motion.js` presets gain `moves: { <moveId>: { ...params } }` and optional
`extends: "<presetId>"` (moves only, merged; a child may set a move to `null` to drop it).
`resolve()` returns `m.moves` with parameters already scaled by the modifiers. Theme exposes
`Theme.move(id)` → params or `null` (null when the switch is off, the preset lacks it, or
Aqua Classic).

### Move catalog (all phases; CC phase marked ●)
| Move | What it does | Presets (to verify in research) |
|---|---|---|
| ● `zoomFromSource` | panel grows from the button that opened it and shrinks back into it; velocity-preserving, reversible mid-flight | iOS 18, iOS 27 |
| ● `glassMorph` | panel morphs from the source button's pill shape (size, radius, position) into the card | iOS 27, HyperOS 4 |
| ● `cascade` | tiles enter row by row on a spring chain; leave in reverse, faster | ColorOS 17 (exact values exist), HyperOS 2–4, OriginOS 6–7 |
| ● `reveal` | a full-screen backdrop behind the panel dims and blurs, ramping with open progress | HyperOS 2–4, iOS |
| ● `elasticReflow` | edit-mode tiles reflow with the preset's bounce and a slight per-tile delay | iOS 18, iOS 27 |
| `islandMorph` | island pill ↔ card morph | One UI 7, One UI 9.5, OriginOS 5 |
| `islandSplit` | the expanded island opens as a separate card under the pill (added by the island research) | HyperOS 3, 4, One UI 9.5 |
| `dropletMerge` | island/dock bubbles merge and split like liquid | OriginOS 6, 7 |
| `rubberBand` | lists stretch past their ends and spring back | iOS 15+ |
| `ripple` | press ripple + surface deformation | One UI 8, 9.5 |
| `iconBounce` | dock icon bounce on launch, spring-predicted | HyperOS 2–4 |
| `microIcons` | toggle icons animate between states | HyperOS 4 |
| `depthPages` | workspace / Settings page switches with 3D depth | One UI 9.5 |
| `wiggle` | lock screen elements wobble on unlock | OriginOS 7 |
| `gestureScaling` | touchpad workspace swipe follows finger speed non-linearly | HyperOS 3, 4 |

One UI 5, ColorOS 15/16: no moves beyond their presets (their listed features are curves or
engine internals).

### Control Center phase
- Moves are **opt-in per panel**: `AnimatedPanel` gains `property var moves: []` (the move ids
  this panel takes part in); only the CC sets it this phase. NotificationCenter, ShellMenu,
  WindowMenu and DockStack stay exactly as today (my call: their own phases add them later).
  With every move null the CC behaves exactly as today (pinned by a test).
- `glassMorph` **includes** starting at the source button: it is a superset of
  `zoomFromSource` (shape morph on top of the grow). iOS 27 sets `zoomFromSource: null` and
  `glassMorph: {…}`; HyperOS 4 has `glassMorph` alone, also starting at its button (my call).
- Source rect: the bar's CC button publishes its screen rect through `Ui` when it toggles the CC;
  keyboard/IPC opens use the button's last known rect.
- `cascade` and `reveal` key off the panel's open progress, so closing mid-cascade reverses.
- **Backdrop (user decision):** `reveal` adds a new full-screen layer per screen, below the CC,
  that dims and blurs what's behind it as the CC opens, like iOS and HyperOS. Clicking the
  backdrop closes the CC (my call; it replaces the outside-click dismissal while shown, so the
  focus grab must not fight it). It exists only while a `reveal` preset's CC is open or closing.
- **Default (user decision):** the switch ships on, so the default HyperOS 4 gets its moves
  (glass morph, cascade, reveal) as soon as they land.
- Research first: one doc per phase with each OS/version's CC choreography, sourced.
  ColorOS 17's cascade mechanics are partly in hand in ColorMotion (`QsModel.java`,
  `QsRows.java`, `ColorOsParams.java`): a COUISpringChain where each row's spring pulls the next
  row's target, one node per grid row, element scale from 0.8 on (0.3, bounce 0.25), elements
  shown at open fraction 0.86, hide alpha response 0.2. Any per-row delay or exit speed-up not
  found there is tagged tuned. iOS/HyperOS/OriginOS come from recreations, official videos
  frame-stepped, or are tagged tuned.

## Tests
- Pure: inheritance merge (child adds/overrides/drops), modifiers scale move params, Classic and
  switch-off give no moves, every move id in a preset exists in the catalog.
- QML: CC with no moves is identical to today; cascade delays ordered by row; reversing mid-open
  never leaves a tile hidden or scaled.
- Live: bursts of the CC open/close per preset, compared side by side with reference footage.

## Left to the builder
- How `reveal` ramps the blur. Hyprland blurs a layer at full strength wherever its alpha is
  above `ignore_alpha`, so a plain alpha fade makes the blur pop on. Options: a Quickshell-side
  blurred copy of the screen/wallpaper whose opacity ramps, or the dim ramping smoothly with the
  Hyprland blur switching on at a threshold. Pick by look and GPU cost; if no smooth blur ramp
  is possible, say so to the user and record the choice.
- Whether the CC window grows to cover the bar button or the morph starts at the window edge.
- File layout of the move pieces (`widgets/moves/…` suggested).

## Later
- Light effects with the visual themes; mouse position standing in for the gyroscope (OriginOS 7
  glint).

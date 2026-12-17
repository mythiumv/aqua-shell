# Riff Boost plugin — design (short)

**Intent.** myth wants Riff's effects pushed past their limits for music (slowed + reverb, nightcore, blown-out edits). Riff already has speed, pitch, speed–pitch link, reverb, distortion, echo and volume gain; only the sliders are capped.

**Finding.** In Riff 0.8.2 the caps live only in the HTML `max` of the sliders (`#slider-reverb|distortion|echo` 100, `#slider-gain` 200). The input handlers and `RiffAudioEngine.applySettings` use the value as-is; `loadSoundSettings` doesn't clamp either.

**Approaches.**
- A. System-wide PipeWire chain in Audio Lab + speed via a Riff plugin. Dropped: Riff already does all of it.
- B. Rebuild the effects in a Riff plugin with Web Audio. Dropped: duplicates Riff.
- **C (picked by myth).** A Riff plugin that lifts the caps to 400%.

**Design.** `extras/riff-aqua-boost.js` (installed to `~/.cache/devsize/plugins/aqua-boost.js`):
- on load: reverb/distortion/echo and gain sliders get `max = 400`; any setting already above the old cap (saved from a previous session, which Riff's startup sync clipped on the slider) is written back to its slider and an `input` event is fired so Riff redraws the fill and label.
- wraps `window.audioEngine.applySettings`: after Riff's code runs, `dryGain` is clamped to ≥ 0 (Riff computes `1 − d/100·0.4`, which goes negative above 250% and flips the clean signal's phase).
- echo: feedback is a fixed 0.35, boost only scales the wet level, so no runaway; nothing to do.
- on stop: restore the original `max` values and `applySettings`; clamp boosted settings down to the old caps and apply them.
- Not covered: Riff's offline "export" render keeps its own dry-gain math (would phase-flip above 250% distortion). Builder's call; documented, not fixed.

**Tests.** qmltestrunner test with a fake DOM/engine like `tst_riffplugin.qml`; a live check in Riff via its DevTools port.

# Signature moves research: lists and presses (2026-12-13)

For `docs/plans/2026-12-13-moves-lists.md`. Same tags as before: **exact** (shipping code or
constants), **derived** (reverse-engineered or frame-stepped), **tuned** (no source; judgement).

## Sources
| Source | What | Trust |
|---|---|---|
| ktiays/fluid-scroll (`src/rubber_band.rs`, `src/spring_back.rs`, Apache-2.0), a reverse-engineered `UIScrollView` | rubber-band formula and coefficient; spring-back as a critically damped spring, response 0.575 s | derived (matches the recordings in its README) |
| Grant Paul's iOS scrolling analysis (gist originell/6961057), holko.pl "UIScrollView's Inertia, Bouncing and Rubber-Banding" | the same formula `(1 − 1/(x·c/d + 1))·d`, c = 0.55, d = the scroll view's size | derived |
| Kivy `DampedScrollEffect` docs | "iOS and Flutter typically use about 0.55" | weak, agrees |
| Mundo Xiaomi (2024-01-19, 2025-10-07), XiaomiTime "hidden animations" | HyperOS/MIUI app icons: the icon's inner layer zooms toward you when an app opens or closes | press only, no timing |
| SamMobile, Android Authority, Samsung Members (One UI 8.5 / 9) | haptics on the volume slider, AOD wake animation from the touch point, media-button motion | press only |
| Blog posts on HyperOS 3 ("animated toggles"), a 24 fps hands-on video (YouTube i75UaXJcVYY) | CC toggles animating | weak: no frames close enough to step |

## Observations
- **iOS rubber band.** Past an end the content follows the finger at
  `rubber(x) = (1 − 1/(x·0.55/d + 1))·d`, where x is how far the finger went past the edge and
  d the view's height: it starts at 0.55× the finger and can never reach d. On release (or when
  momentum carries the list into its end) a critically damped spring with response 0.575 s
  brings it back: `x(t) = (c1 + c2·t)·e^(−λt)`, λ = 2π/0.575, c1 = the stretch,
  c2 = v + λ·c1. A fling that hits the end keeps its velocity and the same spring absorbs it.
- **A mouse wheel has no finger.** iOS has no wheel and macOS only rubber-bands on a trackpad.
  Aqua's users mostly scroll with a wheel, so a wheel notch at the end is treated like a small
  fling into it (same spring, same physics); its strength is tuned.

## Parameters
| Preset | Move | Param | Value | Tag |
|---|---|---|---|---|
| ios-18 (ios-15, ios-27 inherit) | rubberBand | coeff | 0.55 | derived |
| | | spring | (0.575, 1.0) | derived |
| | | range d | the list's own height | derived |
| | | notchPeakPx (one wheel notch at an end, from rest) | 18 | tuned |
| | | maxPeak (cap on any stretch, × d) | 0.12 | tuned (fast flings on an iPhone overshoot ~10 % of the screen) |
| others | rubberBand | none | | — |

## Claims checked
| Claim from the user's list | Holds? | Result |
|---|---|---|
| iOS 15+ "lists stretch past their ends and spring back" | yes | rubberBand, built |
| One UI 8 / 9.5 "press ripple + surface deformation" | no source | nothing found beyond Android's stock ripple; One UI 8.5 adds haptics and an AOD wake that starts at the touch point → not built, told the user |
| HyperOS 2–4 "dock icon bounce on launch, spring-predicted" | not as described | HyperOS zooms the icon's inner layer toward you on open/close; no bounce, no timing → not built, told the user |
| HyperOS 4 "toggle icons animate between states" | weak | only blog mentions (for HyperOS 3), no footage close enough to measure → not built, told the user |

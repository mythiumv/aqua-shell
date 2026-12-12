# Signature moves research: the island (2026-12-12)

For `docs/plans/2026-12-12-moves-island.md`. Same tags as the CC research: **exact** (shipping
code/constants), **derived** (frame-stepped official or real-device footage), **tuned** (no source;
judgement). Springs are (response s, damping ratio); fitted so the spring's 90 % time and 2 % settle
match the frames (fit script: closed-form `springStep`, same as `services/motion.js`).

## Sources
| Source | What | Trust |
|---|---|---|
| OrangeLight "iPhone 15 Dynamic Island - ALL Animations" (YouTube kxELrD0hN_k, 60 fps, camera on a real iPhone 15) | timer pill → expanded, t ≈ 50.05–50.75 s | derived (real device) |
| Xiaomi India "HyperIsland on Xiaomi HyperOS 3" (YouTube _S-VeqvhwEQ, 30 fps, official) | pill → card, t ≈ 6.95–7.55 s and 15.4–16.6 s | derived (official render) |
| Technical Fones "Vivo x300 Origin Island" (YouTube 1Ffs9NNhGHU, 55 fps, camera on a vivo X300, OriginOS 6) | recorder pill → expanded, t ≈ 65.85–66.6 s | derived (real device) |
| PhoneScope "One UI 9.5 Leak: Samsung's New Dynamic Island" (YouTube W8P0Pfo-cks, 30 fps, screen recording of the hidden UI on an S26 Ultra) | timer pill → card, t ≈ 6.9–7.7 s | derived (screen recording, unreleased UI) |
| Android Authority / Notebookcheck on the One UI 9.5 pill (Ice Universe) | the pill is centred around the camera; motion "lacks the elastic, springy quality" of Apple's | derived (press, matches the frames) |
| vivo OriginOS 6/7 pages | "Water droplets merge, separate, and ripple with natural tension"; OriginOS 7: elements "separate and merge like water droplets" | marketing text only |
| OPPO "Silky-Smooth Flow \| ColorOS 17" (YouTube tdNg6LqYLgM, 30 fps) | Fluid Cloud call capsule, t ≈ 22.9 s | weak: the capsule appears across an edit cut |

## Observations
- **iOS (Dynamic Island, iOS 16+):** the pill grows in place: near full size ~13 frames (217 ms)
  after the start, settled ~16 frames (270 ms), no visible overshoot at 60 fps. The old content
  scales up and blurs away over the first ~6 frames (100 ms); the new content arrives blurred and
  slightly small and is sharp by frame ~14 (230 ms). The blur is on the island's content only
  (icons behind stay sharp), so it is the effect, not camera blur.
- **OriginOS 6 (Origin Island):** also grows in place, faster: the old content is gone within
  ~2 frames (35 ms), the pill reaches full size ~7 frames (127 ms) after the tap, the new content
  fades in blurred from ~90 ms and is sharp by ~210 ms. No overshoot.
- **HyperOS 3 (HyperIsland):** the expanded view is a **separate card under the pill**. It appears
  as a faint, blurred, smaller bubble just below the pill and grows downward, sharpening, full in
  ~4–5 frames (130–170 ms). The pill's own content fades out only after the card is there
  (frames 7–12, ~200 ms later), leaving the bare camera cut-out.
- **One UI 9.5 (hidden pill):** also a separate card below the status bar, but the pill empties
  first (its content vanishes in one frame), then the card grows out of a pill-sized shape down to
  full size in ~5 frames (170 ms); its content fades in last and everything settles ~270 ms after
  the card appears. No overshoot, no blur visible.
- **ColorOS 17 (Fluid Cloud):** the capsule shows up across an edit cut, already full size, its
  content sharpening from blur in ~2 frames. Not enough to tell its choreography.
- **OriginOS 6/7 droplets:** no footage shows the island splitting or merging like liquid; the
  droplet line in vivo's text describes the UI in general (and the official trailer's "morphing"
  shots are marketing transitions: a slider turning into a ring, icons morphing).

## Parameters
| Preset | Move | Param | Value | Tag |
|---|---|---|---|---|
| ios-18 (ios-27 inherits) | islandMorph | spring | (0.40, 0.86) → t90 206 ms, settle 272 ms | derived |
| | | out: ms / scale | 100 ms / 1.2 | derived |
| | | in: start / ms / scale | 100 ms / 130 ms / 0.9 | derived (scale tuned) |
| | | blurPx (at Aqua's 26 px pill) | 8 | tuned (Apple's pill is 37 pt; looks like ~⅓ of its height) |
| ios-15 | islandMorph | null | iOS 15 has no Dynamic Island (iPhone 14 Pro / iOS 16) | exact |
| originos-6 (5, 7 inherit) | islandMorph | spring | (0.20, 1.0) → t90 124 ms | derived |
| | | out ms / scale | 40 ms / 1.0 | derived |
| | | in start / ms / scale | 90 ms / 110 ms / 0.95 | derived (scale tuned) |
| | | blurPx | 8 | tuned |
| hyperos-3 (4 inherits) | islandSplit | spring | (0.24, 0.95) → t90 140 ms, settle 200 ms | derived |
| | | card from (w, h) | the pill's size at the pill, gap 6 px below | derived (gap tuned) |
| | | card content in: start / ms, blurPx | 0 / 130 ms, 8 | derived |
| | | pill content out: delay / ms | 170 ms / 200 ms | derived |
| hyperos-2 | islandSplit | null | HyperIsland arrived with HyperOS 3 | exact |
| oneui-9.5 | islandSplit | spring | (0.28, 1.0) → t90 174 ms | derived |
| | | pill content out: delay / ms | 0 / 33 ms | derived |
| | | card content in: start / ms, blurPx | 130 ms / 130 ms, 0 | derived |
| oneui-5…9 | — | none: their live pill sits by the clock, no island | | derived |
| coloros-* | — | none: no clean footage (see above) | | — |

Collapse (card → pill) has no footage for any OS: it plays the same move backwards on the same
spring (tuned). Only the expanded player uses the split; the other modes (media, timer, OSD,
notification peek) stay in the pill and use islandMorph's content blur where the style has it.

## Claims checked
| Claim from the user's list | Holds? | Result |
|---|---|---|
| One UI 7 "Now Bar morph" | partly | the Now Bar lives on the lock screen, not a status-bar island → lock-screen phase |
| One UI 9.5 "pill-island expansions" | yes (hidden UI) | islandSplit, no bounce |
| OriginOS 5 "Atomic Island morphing" | yes | inherits OriginOS 6's islandMorph (same island lineage; no OriginOS 5 footage) |
| OriginOS 6 "water-droplet morphing" | not for the island | no island footage; vivo's text is about the UI in general → not built (told the user) |
| HyperOS 3/4 island | yes | islandSplit |

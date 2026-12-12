# Motion research: HyperOS 2/3/4 and iOS 15/18/27 (Phase 2)

A spring is written as (damping ratio, response in seconds). Mass is 1, stiffness = (2π/response)²
and damping = 4π·ratio/response. Apple's (duration, bounce) maps to response = duration and
ratio = 1 − bounce. A Compose `spring(dampingRatio, stiffness)` maps to response = 2π/√stiffness.

## HyperOS

**Source.** miuix (github.com/compose-miuix-ui/miuix, Apache-2.0, commit of 2026-12-12) is the
open-source Compose recreation of Xiaomi's HyperOS components and Folme motion. Its `folmeSpring`
uses the same response/damping model as Folme. It ships two motion families:
- **classic** (`DialogMotion.Default`, `SheetMotion.Default`, popup utils): the HyperOS 2 look. The
  example app labels it "OS2".
- **glass** (`miuix-glass`, `DialogMotion.Glass`, `SheetMotion.Glass`): the HyperOS 3 launcher and
  liquid-glass motion. The example app labels it "OS3".

| Role | HyperOS 2 (classic) | HyperOS 3 / 4 (glass) |
|---|---|---|
| open | popup scale-in spring(0.9, k 438.6) → **(0.9, 0.300)**, from scale **0.8** (`MiuixPopupUtils` dialog enter) | `GlassMotion.popupEnter` **(0.8, 0.28)**; centred dialogs start 60 px smaller, never below 0.8 → **0.85** for a panel of about 400 px |
| close | dialog exit **200 ms DecelerateEasing(1.5)** = 1−(1−t)³ = bezier **(1/3, 1, 2/3, 1)** exactly | `GlassMotion.popupExit` **(0.95, 0.2)** |
| fade | dim enter **300 ms DecelerateEasing(1.5)** | `GlassMotion.fadeOut` **150 ms linear** (fadeIn is 80 ms; per-site proportions keep the 60 ms open fade near it) |
| fadeOut | dialog dim exit **250 ms DecelerateEasing(1.5)** | **150 ms linear** |
| move | `PagerNavigationSpringSpec` k 322.2, d 32.31 → **(0.9, 0.350)** | `GlassMotion.default` **(0.95, 0.35)** |
| resize | `SheetSlideSpec` **(0.9, 0.38)** | `GlassMotion.navIndicator` **(0.7, 0.4)**, the capsule stretch, used for the island pill |
| press | `SinkFeedback` spring(0.8, k 600) → **(0.8, 0.2565)** | `GlassMotion.pressUp` **(0.99, 0.3)** |
| tint | Switch `TrackColorSpring` (0.99, k 438.6) → **(0.99, 0.300)** | `GlassMotion.navContent` **150 ms bezier (0.33, 0, 0.67, 1)** |
| page | **(0.9, 0.350)** (pager) | **(0.9, 0.350)** (pager, unchanged) |

- **HyperOS 4.** Public changelogs (xiaomi-miui.gr, HyperOS Insider) list motion changes only as
  choreography: One-Take app open/close for third-party apps, landscape app transitions, new
  launcher popup-menu and stacked-widget animations. Those are signature moves (a later step). No
  source gives new spring constants, so HyperOS 4 uses the HyperOS 3 glass values, and its preset
  says so.
- **Aqua's previous motion** was a hand-tuned approximation called "HyperOS 4". It stays available
  as **Aqua · Classic**, so the old feel is one click away.

## iOS

**Sources.**
- **Apple's spring model** (WWDC23 "Animate with springs", `Spring` docs):
  - `.smooth` = (duration 0.5, bounce 0)
  - `.snappy` = (0.5, 0.15)
  - `.bouncy` = (0.5, 0.3)
  - The default `Animation.spring` since iOS 17 is response 0.55, damping fraction 1.0.
- **Before iOS 17,** the SwiftUI `.spring()` default was response 0.55, damping fraction 0.825.
- **`UIView.animate(springDuration:bounce:)`** defaults to (0.5, 0).
- **Core Animation's** default implicit timing is 0.25 s ease-in-out, bezier (0.42, 0, 0.58, 1).
- **Not published:** Apple does not publish SpringBoard's per-surface values (Control Center,
  banners, app launch).
- **How the roles are assigned:** each role uses the system-default spring of its era, matched to
  how the real surface behaves.
  - Up to iOS 16, system panels are critically damped or nearly so, and bounce shows on drops and
    pops.
  - From iOS 26, Liquid Glass makes glass surfaces visibly bouncier when they appear and morph.
  - Every iOS role is therefore marked **tuned (role mapping)**. iOS 27 is to be checked side by
    side against myth's iPhone 17 Pro.

| Role | iOS 15 | iOS 18 | iOS 27 (Liquid Glass) |
|---|---|---|---|
| open | (0.825, 0.55) pre-17 `.spring()` | (0.85, 0.5) `.snappy` | (0.7, 0.5) `.bouncy` |
| close | (1.0, 0.4) | (1.0, 0.4) `.smooth`, faster | (0.85, 0.35) `.snappy`, faster |
| fade | CA default 250 ms (0.42, 0, 0.58, 1) | same | same |
| fadeOut | 200 ms (0.42, 0, 1, 1) ease-in | same | same |
| move | (1.0, 0.55) | (1.0, 0.5) `.smooth` | (0.85, 0.5) `.snappy` |
| resize | (0.825, 0.55) | (0.85, 0.5) | (0.7, 0.5) |
| press | (1.0, 0.3) | (1.0, 0.3) | (0.7, 0.35) (glass buttons swell and settle) |
| tint | 250 ms (0.42, 0, 0.58, 1) | same | same |
| page | (1.0, 0.5) | (1.0, 0.5) | (1.0, 0.5) |
| popFrom | 0.9 | 0.9 | 0.85 |

## Notes
- **Hyprland** gets the same springs (it supports mass/stiffness/damping natively), so windows
  match the panels.
- **Fades are never springs,** so an underdamped fade can't hide a panel early (review minor, Phase 1).

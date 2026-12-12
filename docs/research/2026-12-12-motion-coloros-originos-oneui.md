# Motion research: ColorOS 15–17, OriginOS 5–7, One UI 5–9.5

Researched 2026-12-12 for motion presets Phases 3–4. Same conventions as
`2026-12-12-motion-hyperos-ios.md`: springs as (response s, damping ratio); COUI / One UI "bounce" b
maps to ratio 1 − b (COUISpringForce: stiffness = (2π/response)², ratio = 1 − bounce).
Every value is tagged **exact** (read from shipping code/resources), **derived** (exact source,
mapped onto an Aqua role that the source doesn't name) or **tuned** (no published value).

## Sources

| Source | What it is | Trust |
|---|---|---|
| ColorMotion `ColorOsParams.java` (github.com/juccul/ColorMotion) | constants read from ColorOS 17 SystemUI, build PLK110_17.0.0.105 (OnePlus 15, CN): `OplusPanelAnimationExImpl`, `QSPanelTranslationY`, `NsslAnimParams` | exact; cites the class of each value |
| COUI17 (github.com/TIANLI0/COUI17) | Compose recreation of ColorOS 17's COUI components, cites COUI classes (`COUISpringForce`, `PressParams`, `Animation.COUI.Dialog.Alpha`, `COUIEaseInterpolator`) | exact where a COUI class is cited; its popup code is copied from miuix and ignored |
| SESL (github.com/tribalfs/sesl-androidx, branches main = sesl6, sesl7, sesl8) | Samsung's own One UI support library sources, `appcompat/res/anim`, `res/interpolator`, `values/integers.xml` | exact |
| Oneuix `OneuixMotion.kt` (github.com/Koch2333/Oneuix) | One UI 8 values unpacked from Settings 16 `res/anim`, `res/interpolator` | exact; agrees with SESL8 |
| developer.samsung.com/one-ui/motion/basic.html | Samsung motion guide: basic curve [0.22, 0.25, 0, 1], durations 100–500 ms | exact, no per-surface values |
| vivo.com.cn/originos, 原子动效6.0 FAQ, OriginOS 3/6 launch coverage | qualitative only: "global spring motion", "slight overshoot then settle", "interruptible from the first frame", "deform, separate, merge and rebound" (OriginOS 7) | no numbers |

## Findings

**One UI 6, 7, 8 are identical.** `diff -r` of the sesl6, sesl7 and sesl8 anim/interpolator
resources and integers is empty. No SESL source exists for One UI 5 or 9.5 (9.5 is beta-only, stable
due Q1 2027). The visible changes between One UI versions are system choreography (One UI 7's
launcher/app transitions, One UI 8.5's notification shade), not component curves.

**ColorOS 17 moved its system panels to springs** ("Progressive Motion"): the shade and control
centre run on COUISpringForce springs. ColorOS 15 ("Parallel Animation") and 16 ("Seamless
Animation", rendering-pipeline work; reviewers: "feels just as fluid as before") changed scheduling,
not curves, and no source publishes their values. COUI's window animations
(`Animation.COUI.Dialog.Alpha`: 250 ms scale 0.8→1 + fade on (0.3, 0, 0.1, 1); exit 150 ms on
(0.3, 0, 1, 1)) predate the spring panels and are the best evidence for 15/16.

**OriginOS has no published or recreated values.** Everything is tuned from vivo's own descriptions.

## Values

### ColorOS 17 (exact SystemUI springs, derived role mapping)
| Role | Value | Source |
|---|---|---|
| open | spring (0.3, 0.75), popFrom 0.8 | QS element show: scale from 0.8, response 0.3, bounce 0.25 |
| close | spring (0.2, 0.84) | NSSL scale hide: response 0.2, bounce 0.16 |
| fade | bezier (0.3, 0, 0.1, 1) 250 ms | Animation.COUI.Dialog.Alpha enter |
| fadeOut | bezier (0.3, 0, 1, 1) 150 ms | centre dialog exit |
| move | spring (0.35, 0.85) | QSPanelTranslationY: response 0.35, bounce 0.15 |
| resize | spring (0.3, 0.84) | NSSL scale show: response 0.3, bounce 0.16 |
| press | spring (0.15, 1.0) | PressParams press: response 0.15, bounce 0 |
| tint | spring (0.3, 1.0) | COUIIndication state layer: response 0.3, bounce 0 |
| page | spring (0.6, 1.0) | COUISpringInterpolator(0.6, 0) pager |

### ColorOS 15 / 16 (COUI window animations; 16 = same values as 15)
open bezier (0.3, 0, 0.1, 1) 250 ms popFrom 0.8; close bezier (0.3, 0, 1, 1) 150 ms; fade, fadeOut,
press, tint, page as ColorOS 17; move spring (0.35, 1.0) (COUI search/toolbar spring, no bounce);
resize spring (0.35, 0.65) (CouiScaleVisibility 0.35 / bounce 0.35).

### One UI 5 / 6 / 7 / 8 / 9.5 (exact SESL; all = same values as One UI 8)
| Role | Value | Source |
|---|---|---|
| open | bezier (0.22, 0.25, 0, 1) 350 ms, popFrom 0.8 | sesl_menu_popup_enter: scale 0.8→1, sesl_elastic_50_menu_popup |
| close | bezier (0.33, 0, 0.67, 1) 200 ms | sesl_menu_popup_exit: sine_in_out_33 |
| fade | bezier (0.17, 0.17, 0.2, 1) 150 ms | sesl_dialog_enter alpha, sine_out_80 |
| fadeOut | bezier (0.37, 0, 0.63, 1) 100 ms | sesl_dialog_exit alpha; no interpolator set, so Android's default AccelerateDecelerateInterpolator (derived cubic fit) |
| move | bezier (0.17, 0.17, 0.2, 1) 300 ms | sesl_dialog_enter/exit translate |
| resize | bezier (0.22, 0.25, 0, 1) 350 ms | elastic_50 (popup scale, recoil release) |
| press | linear 100 ms | sesl_recoil_pressed, sesl_recoil_effect_press_duration |
| tint | bezier (0.22, 0.25, 0, 1) 300 ms | SwitchCompat thumb, THUMB_ANIMATION_DURATION 300 |
| page | bezier (0.22, 0.5, 0, 1) 450 ms | sesl_fragment_open_enter |

### OriginOS 5 / 6 / 7 (tuned: vivo publishes no values)
Springs throughout, bounce rising per version as vivo's own copy describes:
OriginOS 5 "damped, physical" → 6 "global spring, slight overshoot then settle" → 7 "deform,
separate, merge and rebound".
| Role | 5 | 6 | 7 |
|---|---|---|---|
| open | (0.4, 0.9) | (0.38, 0.8) | (0.36, 0.72) |
| close | (0.3, 1.0) | (0.28, 1.0) | (0.26, 0.95) |
| move | (0.4, 1.0) | (0.38, 0.9) | (0.36, 0.85) |
| resize | (0.4, 0.9) | (0.38, 0.8) | (0.36, 0.72) |
| press | (0.25, 1.0) | (0.25, 0.85) | (0.25, 0.75) |
| tint | (0.3, 1.0) | (0.3, 1.0) | (0.3, 1.0) |
| page | (0.45, 1.0) | (0.45, 1.0) | (0.45, 0.95) |
fade bezier (0.25, 0.1, 0.25, 1) 250 ms, fadeOut (0.4, 0, 1, 1) 180 ms; popFrom 0.85 / 0.85 / 0.8.

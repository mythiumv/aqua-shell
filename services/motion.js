.pragma library

// Motion presets: each phone OS's animation feel as data, plus the spring math that turns a real
// spring (response + damping ratio, the way Apple and Xiaomi publish them) into something Qt and
// Hyprland can play. Pure: no QML imports, unit-tested in tests/tst_motion.qml.

// ── Spring math (mass 1) ──

// unit step response of a damped spring at t seconds: position x (0 → 1) and velocity v
function springStep(t, response, ratio) {
    const w0 = 2 * Math.PI / response, z = ratio;
    if (t <= 0) return { x: 0, v: 0 };
    if (Math.abs(z - 1) < 1e-6) {
        const e = Math.exp(-w0 * t);
        return { x: 1 - e * (1 + w0 * t), v: w0 * w0 * t * e };
    }
    if (z < 1) {
        const wd = w0 * Math.sqrt(1 - z * z), e = Math.exp(-z * w0 * t);
        return {
            x: 1 - e * (Math.cos(wd * t) + (z * w0 / wd) * Math.sin(wd * t)),
            v: e * (w0 * w0 / wd) * Math.sin(wd * t)
        };
    }
    const s = Math.sqrt(z * z - 1), r1 = -w0 * (z - s), r2 = -w0 * (z + s);
    const e1 = Math.exp(r1 * t), e2 = Math.exp(r2 * t);
    return { x: 1 + (r2 * e1 - r1 * e2) / (r1 - r2), v: r1 * r2 * (e1 - e2) / (r1 - r2) };
}

// first time after which the spring stays within 0.5 % of the target (and nearly still)
function settleTime(response, ratio) {
    const w0 = 2 * Math.PI / response;
    const decay = ratio < 1 ? ratio * w0 : w0 * (ratio - Math.sqrt(Math.max(0, ratio * ratio - 1)));
    const horizon = Math.min(6, 10 / Math.max(decay, 1e-3));
    for (let t = horizon; t > 0; t -= 0.001) {
        const p = springStep(t, response, ratio);
        if (Math.abs(p.x - 1) >= 0.005 || Math.abs(p.v) >= 0.05) return Math.min(horizon, t + 0.001);
    }
    return 0.001;
}

function r5(n) { return Math.round(n * 1e5) / 1e5; }

// the spring as a Qt easing.bezierCurve over its settle duration: 10 cubic Hermite segments,
// denser at the start where a spring moves fastest. Qt's BezierSpline hangs or crashes with 12+
// segments (tests/tst_motion.qml pins the limit).
var SPRING_SEGMENTS = 10;
function springToBezier(response, ratio) {
    const T = settleTime(response, ratio), N = SPRING_SEGMENTS, curve = [];
    let u0 = 0, p0 = springStep(0, response, ratio);
    for (let i = 1; i <= N; i++) {
        const u1 = Math.pow(i / N, 1.5), h = u1 - u0, p1 = springStep(u1 * T, response, ratio);
        const y0 = p0.x, d0 = p0.v * T, y1 = i === N ? 1 : p1.x, d1 = p1.v * T;
        curve.push(r5(u0 + h / 3), r5(y0 + h / 3 * d0), r5(u1 - h / 3), r5(y1 - h / 3 * d1),
                   i === N ? 1 : r5(u1), i === N ? 1 : r5(y1));
        u0 = u1; p0 = p1;
    }
    return { duration: Math.round(T * 1000), curve: curve };
}

function springToKD(response, ratio) {
    const w0 = 2 * Math.PI / response;
    return { stiffness: w0 * w0, damping: 2 * ratio * w0 };
}

function kdToSpring(stiffness, damping) {
    const w0 = Math.sqrt(stiffness);
    return { response: 2 * Math.PI / w0, ratio: damping / (2 * w0) };
}

// ── Presets ──

var ROLES = ["open", "close", "fade", "fadeOut", "move", "resize", "press", "tint", "page"];
var QT_EASINGS = ["Linear", "OutBack", "InCubic", "OutCubic", "InQuint", "OutQuart"];
var OS_ORDER = ["aqua", "hyperos", "ios", "coloros", "originos", "oneui"];
// Over-exaggerated stretches these (today's Theme.k); the rest follow speed only
// signature moves (docs/specs/2026-12-12-signature-moves-design.md); params per preset in `moves`,
// inherited through `extends` (a move set to null is dropped)
var MOVES = ["glassMorph", "cascade", "reveal", "elasticReflow", "islandMorph", "islandSplit", "rubberBand"];

var WILD_STRETCH = ["open", "move", "resize", "press"];

// A role is one of:
//   { qt: <QT_EASINGS name>, ms, overshoot? }     a Qt named easing (only Aqua's own baseline uses these)
//   { bezier: [x1, y1, x2, y2], ms }              a cubic-bezier curve, as curve-based OSes publish them
//   { spring: { response, ratio } }               a physical spring, as Apple / Xiaomi publish them
// plus an optional physics: { stiffness, damping } | { response, ratio } for SpringValue users.
var PRESETS = {
    // Aqua's own hand-tuned motion (Phase 1's "HyperOS 4"): the base every call site's duration
    // is written against
    "aqua-classic": {
        os: "aqua", osLabel: "Aqua", version: "Classic",
        popFrom: 0.86,
        roles: {
            open:    { qt: "OutBack",  ms: 520, overshoot: 1.25 },
            close:   { qt: "InCubic",  ms: 200 },
            fade:    { qt: "Linear",   ms: 160 },
            fadeOut: { qt: "InQuint",  ms: 200 },
            move:    { qt: "OutCubic", ms: 340, physics: { stiffness: 300, damping: 23.5 } },
            resize:  { qt: "OutBack",  ms: 520, overshoot: 1.25, physics: { stiffness: 300, damping: 23.5 } },
            press:   { qt: "OutBack",  ms: 300, overshoot: 1.25 },
            tint:    { qt: "Linear",   ms: 160 },
            page:    { qt: "OutQuart", ms: 1000 }
        },
        hypr: null,   // hyprland.lua's own curves
        sources: ["Aqua's own hand-tuned HyperOS-like motion (the Phase 1 baseline)"]
    }
};

// ── HyperOS (Folme) ── docs/research/2026-12-12-motion-hyperos-ios.md
// Values from miuix (github.com/compose-miuix-ui/miuix), the open-source Compose recreation of
// HyperOS components and Folme springs: "classic" = HyperOS 2, "glass" = HyperOS 3.
var OUT_CUBIC = [1 / 3, 1, 2 / 3, 1];          // Android DecelerateInterpolator(1.5) = 1-(1-t)^3, exact
var K438 = 2 * Math.PI / Math.sqrt(438.6);     // Compose spring stiffness 438.6 as a response (0.300 s)

PRESETS["hyperos-2"] = {
    os: "hyperos", osLabel: "HyperOS", version: "2",
    popFrom: 0.8,
    roles: {
        open:    { spring: { response: K438, ratio: 0.9 } },
        close:   { bezier: OUT_CUBIC, ms: 200 },
        fade:    { bezier: OUT_CUBIC, ms: 300 },
        fadeOut: { bezier: OUT_CUBIC, ms: 250 },
        move:    { spring: { response: 2 * Math.PI / Math.sqrt(322.2), ratio: 32.31 / (2 * Math.sqrt(322.2)) } },
        resize:  { spring: { response: 0.38, ratio: 0.9 } },
        press:   { spring: { response: 2 * Math.PI / Math.sqrt(600), ratio: 0.8 } },
        tint:    { spring: { response: K438, ratio: 0.99 } },
        page:    { spring: { response: 2 * Math.PI / Math.sqrt(322.2), ratio: 32.31 / (2 * Math.sqrt(322.2)) } }
    },
    hypr: {},
    sources: [
        "miuix MiuixPopupUtils: dialog/popup scale-in from 0.8 on spring(0.9, k 438.6)",
        "miuix DialogMotion.Default: exit 200 ms DecelerateEasing(1.5); dim 300 ms in, 250 ms out",
        "miuix PagerNavigationSpringSpec: k 322.2, d 32.31 (move, page)",
        "miuix SheetSlideSpec (0.9, 0.38) (resize); SinkFeedback spring(0.8, k 600) (press)",
        "miuix Switch TrackColorSpring (0.99, k 438.6) (tint)"
    ]
};

var HYPEROS_GLASS_ROLES = {
    open:    { spring: { response: 0.28, ratio: 0.8 } },
    close:   { spring: { response: 0.2, ratio: 0.95 } },
    fade:    { bezier: [0, 0, 1, 1], ms: 150 },
    fadeOut: { bezier: [0, 0, 1, 1], ms: 150 },
    move:    { spring: { response: 0.35, ratio: 0.95 } },
    resize:  { spring: { response: 0.4, ratio: 0.7 } },
    press:   { spring: { response: 0.3, ratio: 0.99 } },
    tint:    { bezier: [0.33, 0, 0.67, 1], ms: 150 },
    page:    { spring: { response: 2 * Math.PI / Math.sqrt(322.2), ratio: 32.31 / (2 * Math.sqrt(322.2)) } }
};
var HYPEROS_GLASS_SOURCES = [
    "miuix GlassMotion: popupEnter (0.8, 0.28), popupExit (0.95, 0.2), default (0.95, 0.35), navIndicator (0.7, 0.4), pressUp (0.99, 0.3), fadeOut 150 ms linear, navContent 150 ms (0.33, 0, 0.67, 1)",
    "miuix DialogMotion: centred panel starts 60 px smaller, never below 0.8 (0.85 for a ~400 px panel)",
    "miuix PagerNavigationSpringSpec: k 322.2, d 32.31 (page)"
];

PRESETS["hyperos-3"] = {
    os: "hyperos", osLabel: "HyperOS", version: "3",
    popFrom: 0.85, roles: HYPEROS_GLASS_ROLES, hypr: {},
    sources: HYPEROS_GLASS_SOURCES
};

PRESETS["hyperos-4"] = {
    os: "hyperos", osLabel: "HyperOS", version: "4",
    popFrom: 0.85, roles: HYPEROS_GLASS_ROLES, hypr: {},
    sources: ["same values as hyperos-3: HyperOS 4's published motion changes are choreography (One-Take app transitions, launcher popup menus), not new springs"].concat(HYPEROS_GLASS_SOURCES)
};

// ── iOS ── docs/research/2026-12-12-motion-hyperos-ios.md
// Apple publishes its spring model (duration + bounce → response, ratio = 1 - bounce) and the
// system-default springs of each era, not SpringBoard's per-surface values. Each role uses its
// era's default spring as the real surface behaves ("tuned (role mapping)").
var CA_EASE = [0.42, 0, 0.58, 1];      // Core Animation default ease-in-out, 0.25 s
var CA_EASE_IN = [0.42, 0, 1, 1];
var IOS_SOURCES = [
    "Apple WWDC23 'Animate with springs' / SwiftUI Spring: smooth (0.5, bounce 0), snappy (0.5, 0.15), bouncy (0.5, 0.3); ratio = 1 - bounce",
    "SwiftUI .spring() before iOS 17: response 0.55, damping fraction 0.825; Animation.spring since iOS 17: 0.55, 1.0",
    "UIKit UIView.animate(springDuration:bounce:) defaults (0.5, 0); Core Animation default timing 0.25 s ease-in-out",
    "tuned (role mapping): Apple does not publish SpringBoard's per-surface springs"
];
function iosPreset(version, popFrom, r) {
    return {
        os: "ios", osLabel: "iOS", version: version, popFrom: popFrom, hypr: {},
        sources: IOS_SOURCES,
        roles: {
            open: { spring: r.open }, close: { spring: r.close },
            fade: { bezier: CA_EASE, ms: 250 }, fadeOut: { bezier: CA_EASE_IN, ms: 200 },
            move: { spring: r.move }, resize: { spring: r.resize }, press: { spring: r.press },
            tint: { bezier: CA_EASE, ms: 250 }, page: { spring: { response: 0.5, ratio: 1.0 } }
        }
    };
}
PRESETS["ios-15"] = iosPreset("15", 0.9, {
    open: { response: 0.55, ratio: 0.825 }, close: { response: 0.4, ratio: 1.0 },
    move: { response: 0.55, ratio: 1.0 }, resize: { response: 0.55, ratio: 0.825 }, press: { response: 0.3, ratio: 1.0 }
});
PRESETS["ios-18"] = iosPreset("18", 0.9, {
    open: { response: 0.5, ratio: 0.85 }, close: { response: 0.4, ratio: 1.0 },
    move: { response: 0.5, ratio: 1.0 }, resize: { response: 0.5, ratio: 0.85 }, press: { response: 0.3, ratio: 1.0 }
});
// Liquid Glass (iOS 26+): glass surfaces appear and morph with visible bounce
PRESETS["ios-27"] = iosPreset("27", 0.85, {
    open: { response: 0.5, ratio: 0.7 }, close: { response: 0.35, ratio: 0.85 },
    move: { response: 0.5, ratio: 0.85 }, resize: { response: 0.5, ratio: 0.7 }, press: { response: 0.35, ratio: 0.7 }
});

// ── ColorOS ── docs/research/2026-12-12-motion-coloros-originos-oneui.md
// COUISpringForce: stiffness (2π/response)², ratio 1 − bounce
var COUI_FADE = { bezier: [0.3, 0, 0.1, 1], ms: 250 };      // Animation.COUI.Dialog.Alpha enter
var COUI_FADE_OUT = { bezier: [0.3, 0, 1, 1], ms: 150 };    // centre dialog exit
var COUI_SHARED = {
    press: { spring: { response: 0.15, ratio: 1.0 } },       // PressParams press
    tint: { spring: { response: 0.3, ratio: 1.0 } },         // COUIIndication state layer
    page: { spring: { response: 0.6, ratio: 1.0 } }          // COUISpringInterpolator(0.6, 0)
};
var COLOROS_15_ROLES = {
    open: COUI_FADE, close: COUI_FADE_OUT, fade: COUI_FADE, fadeOut: COUI_FADE_OUT,
    move: { spring: { response: 0.35, ratio: 1.0 } },        // COUI search/toolbar spring, no bounce
    resize: { spring: { response: 0.35, ratio: 0.65 } },     // CouiScaleVisibility 0.35 / bounce 0.35
    press: COUI_SHARED.press, tint: COUI_SHARED.tint, page: COUI_SHARED.page
};
var COLOROS_15_SOURCES = [
    "COUI17 (Compose recreation citing COUI classes): Animation.COUI.Dialog.Alpha 250 ms scale 0.8→1 on (0.3, 0, 0.1, 1), centre exit 150 ms (0.3, 0, 1, 1)",
    "COUISpringForce values: search/toolbar (0.35, bounce 0), CouiScaleVisibility (0.35, bounce 0.35), PressParams press (0.15, 0), COUIIndication (0.3, 0), pager COUISpringInterpolator(0.6, 0)",
    "ColorOS 15 Parallel Animation / 16 Seamless Animation changed scheduling, not published curves"
];
PRESETS["coloros-15"] = { os: "coloros", osLabel: "ColorOS", version: "15", popFrom: 0.8, hypr: {},
    roles: COLOROS_15_ROLES, sources: COLOROS_15_SOURCES };
PRESETS["coloros-16"] = { os: "coloros", osLabel: "ColorOS", version: "16", popFrom: 0.8, hypr: {},
    roles: COLOROS_15_ROLES,
    sources: ["same values as coloros-15: ColorOS 16's Seamless Animation is rendering-pipeline work"].concat(COLOROS_15_SOURCES) };
PRESETS["coloros-17"] = { os: "coloros", osLabel: "ColorOS", version: "17", popFrom: 0.8, hypr: {},
    roles: {
        open: { spring: { response: 0.3, ratio: 0.75 } },    // QS element show: from 0.8, 0.3 / bounce 0.25
        close: { spring: { response: 0.2, ratio: 0.84 } },   // NSSL scale hide 0.2 / bounce 0.16
        fade: COUI_FADE, fadeOut: COUI_FADE_OUT,
        move: { spring: { response: 0.35, ratio: 0.85 } },   // QSPanelTranslationY 0.35 / bounce 0.15
        resize: { spring: { response: 0.3, ratio: 0.84 } },  // NSSL scale show 0.3 / bounce 0.16
        press: COUI_SHARED.press, tint: COUI_SHARED.tint, page: COUI_SHARED.page
    },
    sources: [
        "ColorOS 17 SystemUI PLK110_17.0.0.105 via ColorMotion ColorOsParams: OplusPanelAnimationExImpl, QSPanelTranslationY, NsslAnimParams",
        "COUI17: COUISpringForce component springs (press, tint, page)"
    ] };

// ── One UI ── Samsung SESL resources (sesl6 = sesl7 = sesl8, byte-identical)
var SESL_ELASTIC_50 = [0.22, 0.25, 0, 1];   // sesl_elastic_50_menu_popup, recoil release, basic curve
var SESL_SINE_OUT_80 = [0.17, 0.17, 0.2, 1];
var ONEUI_ROLES = {
    open: { bezier: SESL_ELASTIC_50, ms: 350 },              // sesl_menu_popup_enter: scale 0.8→1
    close: { bezier: [0.33, 0, 0.67, 1], ms: 200 },          // sesl_menu_popup_exit: sine_in_out_33
    fade: { bezier: SESL_SINE_OUT_80, ms: 150 },             // sesl_dialog_enter alpha
    // sesl_dialog_exit alpha sets no interpolator, so Android plays AccelerateDecelerateInterpolator
    // (cos ease-in-out ≈ cubic (0.37, 0, 0.63, 1)): derived
    fadeOut: { bezier: [0.37, 0, 0.63, 1], ms: 100 },
    move: { bezier: SESL_SINE_OUT_80, ms: 300 },             // sesl_dialog_enter/exit translate
    // physics (derived): a critically damped spring settling in elastic_50's 350 ms, for drags
    resize: { bezier: SESL_ELASTIC_50, ms: 350, physics: { response: 0.42, ratio: 1.0 } },
    press: { bezier: [0, 0, 1, 1], ms: 100 },                // sesl_recoil_pressed, 100 ms
    tint: { bezier: SESL_ELASTIC_50, ms: 300 },              // SwitchCompat thumb 300 ms
    page: { bezier: [0.22, 0.5, 0, 1], ms: 450 }             // sesl_fragment_open_enter
};
var ONEUI_SOURCES = [
    "Samsung SESL (github.com/tribalfs/sesl-androidx, sesl6/7/8 branches, identical): appcompat res/anim, res/interpolator, values/integers",
    "Oneuix OneuixMotion (One UI 8 Settings 16 unpacked) agrees; developer.samsung.com One UI basic curve [0.22, 0.25, 0, 1]"
];
for (const v of ["5", "6", "7", "8", "9.5"]) PRESETS["oneui-" + v] = {
    os: "oneui", osLabel: "One UI", version: v, popFrom: 0.8, hypr: {}, roles: ONEUI_ROLES,
    sources: (v === "8" ? [] : ["same values as oneui-8: " + (v === "5" || v === "9.5"
        ? "no SESL source for One UI " + v + "; One UI 6-8 are identical, so 8 stands in"
        : "SESL resources are byte-identical across One UI 6, 7 and 8")]).concat(ONEUI_SOURCES)
};

// ── OriginOS ── no published or recreated values: tuned from vivo's own descriptions
function originPreset(version, popFrom, o) {
    const sp = (r, z) => ({ spring: { response: r, ratio: z } });
    return {
        os: "originos", osLabel: "OriginOS", version: version, popFrom: popFrom, hypr: {},
        sources: [
            "tuned: vivo publishes no motion values and no open-source recreation exists; bounce follows vivo's descriptions per version",
            "vivo.com.cn: OriginOS 5 damped physical motion; 原子动效 6.0 global spring motion with slight overshoot; OriginOS 7 原子动效 7.0 deform, separate, merge and rebound, interruptible from the first frame"
        ],
        roles: {
            open: sp(o[0], o[1]), close: sp(o[2], o[3]),
            fade: { bezier: [0.25, 0.1, 0.25, 1], ms: 250 }, fadeOut: { bezier: [0.4, 0, 1, 1], ms: 180 },
            move: sp(o[4], o[5]), resize: sp(o[0], o[1]), press: sp(0.25, o[6]),
            tint: sp(0.3, 1.0), page: sp(0.45, o[7])
        }
    };
}
//                                          open        close       move        press page
PRESETS["originos-5"] = originPreset("5", 0.85, [0.4, 0.9,  0.3, 1.0,   0.4, 1.0,   1.0,  1.0]);
PRESETS["originos-6"] = originPreset("6", 0.85, [0.38, 0.8, 0.28, 1.0,  0.38, 0.9,  0.85, 1.0]);
PRESETS["originos-7"] = originPreset("7", 0.8,  [0.36, 0.72, 0.26, 0.95, 0.36, 0.85, 0.75, 0.95]);

// ── signature moves: Control Center (docs/research/2026-12-12-moves-cc.md) ──
PRESETS["ios-18"].moves = {
    reveal: { dim: 0.1, blur: true, backdropScale: 0.95 },
    cascade: { fromScale: 1, scaleStep: 0, fromY: -12, spring: { response: 0.5, ratio: 0.85 }, responseStep: 0,
               staggerMs: 33, showAt: 0.3, fade: { response: 0.25, ratio: 1 }, fadeOut: { response: 0.2, ratio: 1 } },
    elasticReflow: { delayMs: 15, spring: { response: 0.5, ratio: 0.85 } }
};
PRESETS["ios-15"].extends = "ios-18";      // same moves as ios-18 (no iOS 15 footage)
PRESETS["ios-27"].extends = "ios-18";
PRESETS["ios-27"].moves = { cascade: null,
    glassMorph: { spring: { response: 0.5, ratio: 0.7 }, contentAt: 0.35, radiusFrom: "pill" } };
var HYPEROS_CC_MOVES = {
    reveal: { dim: 0.2, blur: true, backdropScale: 1 },
    cascade: { fromScale: 1, scaleStep: 0, fromY: -16, spring: { response: 0.35, ratio: 0.95 }, responseStep: 0,
               staggerMs: 25, showAt: 0.2, fade: { response: 0.2, ratio: 1 }, fadeOut: { response: 0.15, ratio: 1 } }
};
PRESETS["hyperos-3"].moves = HYPEROS_CC_MOVES;
PRESETS["hyperos-2"].extends = "hyperos-3";
PRESETS["hyperos-4"].extends = "hyperos-3";
var BACKDROP_ONLY = { reveal: { dim: 0.2, blur: true, backdropScale: 1 } };
PRESETS["coloros-15"].moves = BACKDROP_ONLY;
PRESETS["coloros-16"].moves = BACKDROP_ONLY;
PRESETS["coloros-17"].moves = {
    reveal: { dim: 0.2, blur: true, backdropScale: 1 },
    // ColorOS 17 SystemUI QsModel: row n from 0.8 − 0.05n, response 0.3 + 0.05(n+1), 16 ms apart
    cascade: { fromScale: 0.8, scaleStep: 0.05, fromY: -27, spring: { response: 0.3, ratio: 0.75 }, responseStep: 0.05,
               staggerMs: 16, showAt: 0.86, fade: { response: 0.35, ratio: 1 }, fadeOut: { response: 0.2, ratio: 1 } }
};
PRESETS["originos-6"].moves = {
    reveal: { dim: 0.15, blur: true, backdropScale: 1 },
    cascade: { fromScale: 0.8, scaleStep: 0, fromY: 0, spring: { response: 0.38, ratio: 0.8 }, responseStep: 0,
               staggerMs: 33, showAt: 0.15, fade: { response: 0.2, ratio: 1 }, fadeOut: { response: 0.15, ratio: 1 } }
};
PRESETS["originos-5"].extends = "originos-6";
PRESETS["originos-7"].extends = "originos-6";
for (const v of ["5", "6", "7", "8", "9.5"]) PRESETS["oneui-" + v].moves = { reveal: { dim: 0.3, blur: true, backdropScale: 1 } };

// ── signature moves: the island (docs/research/2026-12-12-moves-island.md) ──
// grows in place, old content blurs away bigger, new content sharpens in (iPhone 15 footage, 60 fps)
PRESETS["ios-18"].moves.islandMorph = { spring: { response: 0.4, ratio: 0.86 }, outMs: 100, outScale: 1.2,
                                        inStartMs: 100, inMs: 130, inScale: 0.9, blurPx: 8 };
PRESETS["ios-15"].moves = { islandMorph: null };   // no Dynamic Island before iOS 16
// same in place, faster, no overshoot (vivo X300 footage, 55 fps)
PRESETS["originos-6"].moves.islandMorph = { spring: { response: 0.2, ratio: 1 }, outMs: 40, outScale: 1,
                                            inStartMs: 90, inMs: 110, inScale: 0.95, blurPx: 8 };
// the expanded view is a card under the pill; the pill empties after it arrives (Xiaomi, 30 fps)
PRESETS["hyperos-3"].moves = Object.assign({}, HYPEROS_CC_MOVES, {
    islandSplit: { spring: { response: 0.24, ratio: 0.95 }, gap: 6, pillOutDelayMs: 170, pillOutMs: 200,
                   inStartMs: 0, inMs: 130, blurPx: 8 } });
PRESETS["hyperos-2"].moves = { islandSplit: null };   // HyperIsland arrived with HyperOS 3
// the pill empties first, then a card grows out of it, no bounce (hidden UI, screen recording)
PRESETS["oneui-9.5"].moves.islandSplit = { spring: { response: 0.28, ratio: 1 }, gap: 6, pillOutDelayMs: 0, pillOutMs: 33,
                                           inStartMs: 130, inMs: 130, blurPx: 0 };

// ── signature moves: lists (docs/research/2026-12-13-moves-lists.md) ──
// UIScrollView: stretch (1 − 1/(x·c/d + 1))·d, critically damped spring back (fluid-scroll);
// a wheel notch at an end acts as a small fling into it (tuned), any stretch ≤ maxPeak × height
PRESETS["ios-18"].moves.rubberBand = { coeff: 0.55, spring: { response: 0.575, ratio: 1 }, notchPeakPx: 18, maxPeak: 0.12 };

function presetId(id) {
    return typeof id === "string" && Object.prototype.hasOwnProperty.call(PRESETS, id) ? id : "hyperos-4";
}

// visible presets grouped by OS, for the Settings picker
function catalog() {
    const out = [];
    for (const os of OS_ORDER) {
        const versions = [];
        let label = "";
        for (const id in PRESETS) {
            const p = PRESETS[id];
            if (p.os !== os || p.hidden) continue;
            label = p.osLabel;
            versions.push({ id: id, label: p.version });
        }
        // numeric versions ascending; named ones (Classic) first
        versions.sort((a, b) => (parseFloat(a.label) || -1) - (parseFloat(b.label) || -1));
        if (versions.length) out.push({ os: os, label: label, versions: versions });
    }
    return out;
}

// Over-exaggerated: keep a spring's reach but drop most of its damping (floor keeps it settling
// within a few seconds, so the curve never has to jump onto the target)
function wildRatio(ratio) { return Math.max(0.2, ratio * 0.3); }

var _bezierMemo = {};
function _spring(response, ratio) {
    const key = response + "|" + ratio;
    if (!_bezierMemo[key]) _bezierMemo[key] = springToBezier(response, ratio);
    return _bezierMemo[key];
}

// preset + Speed / Extra smooth / Over-exaggerated → per-role animation parameters
//   mods: { speed, smooth, wild } exactly as Theme computes them
function resolve(id, mods) {
    mods = mods || {};
    const speed = Number(mods.speed) > 0 ? Number(mods.speed) : 1;
    const smooth = !!mods.smooth, wild = !!mods.wild;
    const p = PRESETS[presetId(id)], base = PRESETS["aqua-classic"].roles;
    const pop = wild ? 0.35 : smooth ? Math.round((1 - (1 - p.popFrom) * 0.57) * 100) / 100 : p.popFrom;
    const out = {};
    for (const role of ROLES) {
        const d = p.roles[role];
        const factor = speed * (wild && WILD_STRETCH.indexOf(role) >= 0 ? 1.7 : 1);
        const r = { kind: "qt", easing: "", curve: [], overshoot: 1.25, base: base[role].ms, ms: 0,
                    duration: 0, spring: false, stiffness: 0, damping: 0, popFrom: pop };
        if (d.spring) {
            let ratio = d.spring.ratio;
            if (smooth) ratio = Math.max(ratio, 1);
            if (wild) ratio = wildRatio(ratio);
            const b = _spring(d.spring.response, ratio);
            r.kind = "curve"; r.curve = b.curve; r.ms = b.duration; r.spring = true;
        } else if (d.bezier && !(wild && WILD_STRETCH.indexOf(role) >= 0)) {
            r.kind = "curve"; r.curve = d.bezier.concat([1, 1]); r.ms = d.ms;
        } else {
            r.easing = d.qt && QT_EASINGS.indexOf(d.qt) >= 0 ? d.qt : d.qt ? "Linear" : "OutBack";
            r.ms = d.ms;
            r.overshoot = wild ? 3.4 : smooth ? 0.5 : (d.overshoot !== undefined ? d.overshoot : 1.25);
        }
        // a softened spring is already slower; only Speed stretches it, not Over-exaggerated too
        r.duration = Math.round(r.ms * (r.spring ? speed : factor));
        const ph = d.physics || (d.spring ? { response: d.spring.response, ratio: d.spring.ratio } : null);
        if (ph) {
            const kd = ph.stiffness !== undefined ? ph : springToKD(ph.response, ph.ratio);
            r.stiffness = kd.stiffness; r.damping = kd.damping;
        }
        out[role] = r;
    }
    // Panel close opacity (AnimatedPanel): Hyprland blurs only pixels above 30 % alpha, so the
    // frost would vanish mid-close. Hold solid for the close motion, then play the preset's fade.
    out.moves = _scaleMoves(_movesOf(presetId(id)), speed, smooth, wild);
    const f = out.fadeOut, hold = Math.max(0, out.close.duration - f.duration);
    f.heldDuration = f.duration + hold;
    if (f.kind === "curve") {
        const h = hold / f.heldDuration, sc = 1 - h;
        f.heldCurve = hold <= 0 ? f.curve : [h / 3, 0, 2 * h / 3, 0, h, 0].concat(
            f.curve.map((v, i) => i % 2 ? v : Math.round((h + sc * v) * 1e5) / 1e5));
    }
    return out;
}

// merged moves of a preset: parent (extends) first, child keys override per move, null drops
function _movesOf(id, seen) {
    const p = PRESETS[id];
    if (!p) return {};
    seen = seen || [];
    if (seen.indexOf(id) >= 0) return {};
    const out = p.extends ? _movesOf(p.extends, seen.concat([id])) : {};
    const own = p.moves || {};
    for (const k in own) {
        if (own[k] === null) delete out[k];
        else out[k] = Object.assign({}, out[k] || {}, own[k]);
    }
    return out;
}

// modifiers: *Ms keys × speed; springs: response × speed, ratio wild/smooth like the roles
function _scaleMoves(moves, speed, smooth, wild) {
    const out = {};
    for (const k in moves) {
        const m = {};
        for (const key in moves[k]) {
            const v = moves[k][key];
            if (v && typeof v === "object" && v.response !== undefined && v.ratio !== undefined) {
                let ratio = v.ratio;
                if (smooth) ratio = Math.max(ratio, 1);
                if (wild) ratio = wildRatio(ratio);
                const kd = springToKD(v.response * speed, ratio);
                m[key] = { response: v.response * speed, ratio: ratio, stiffness: kd.stiffness, damping: kd.damping };
            } else if (key === "responseStep" && typeof v === "number") {
                m[key] = v * speed;
            } else if (/Ms$/.test(key) && typeof v === "number") {
                m[key] = Math.round(v * speed);
            } else m[key] = v;
        }
        out[k] = m;
    }
    return out;
}

// ── Hyprland ──

function _num(v, lo, hi) {
    const n = Number(v);
    return Math.round(Math.max(lo, Math.min(hi, isFinite(n) ? n : lo)) * 100) / 100;
}

// leaf → [role, style]; popin styles use the preset's popFrom
var HYPR_LEAVES = [
    ["windows", "move", ""], ["windowsMove", "move", ""],
    ["windowsIn", "open", "popin"], ["layersIn", "open", "popin"],
    ["windowsOut", "close", "popin"], ["layersOut", "close", "popin"],
    ["fadeIn", "fade", ""], ["fadeLayersIn", "fade", ""],
    ["fadeOut", "fadeOut", ""], ["fadeLayersOut", "fadeOut", ""],
    ["layers", "resize", ""],
    ["workspaces", "page", "slide"], ["specialWorkspace", "page", "slidevert"]
];

// The preset's window / layer / workspace curves as Hyprland Lua; "" = keep hyprland.lua's own.
// Hyprland (hyprutils) ignores `speed` for spring curves: they run on real elapsed time from
// mass/stiffness/damping alone (AnimatedVariable::getCurveStep → advanceSpring). Bezier leaves
// take speed in 100 ms units.
function hyprLua(id) {
    const pid = presetId(id);
    if (pid !== id || !PRESETS[pid].hypr) return "";
    // Hyprland can't play Qt's named easings; such a preset keeps hyprland.lua's curves
    for (const role of ROLES) if (PRESETS[pid].roles[role].qt) return "";
    const m = resolve(pid, { speed: 1 });
    const popin = Math.round(_num(m.open.popFrom * 100, 10, 100));
    let lua = "function()\n";
    for (const role of ROLES) {
        const r = m[role], name = "aquaM_" + role;
        if (r.spring) {
            lua += `    hl.curve("${name}", { type = "spring", mass = 1, stiffness = ${_num(r.stiffness, 1, 2000)}, damping = ${_num(r.damping, 0.1, 200)} })\n`;
        } else {
            const c = r.curve;
            lua += `    hl.curve("${name}", { type = "bezier", points = { {${_num(c[0], 0, 1)}, ${_num(c[1], -1, 2)}}, {${_num(c[2], 0, 1)}, ${_num(c[3], -1, 2)}} } })\n`;
        }
    }
    for (const [leaf, role, style] of HYPR_LEAVES) {
        const r = m[role];
        const curve = r.spring ? `spring = "aquaM_${role}"` : `bezier = "aquaM_${role}"`;
        const speed = r.spring ? 5 : _num(r.ms / 100, 0.5, 20);
        const st = style === "popin" ? `, style = "popin ${popin}%"` : style ? `, style = "${style}"` : "";
        lua += `    hl.animation({ leaf = "${leaf}", enabled = true, speed = ${speed}, ${curve}${st} })\n`;
    }
    return lua + "end";
}

// Duration at one call site. ms = what the site uses under HyperOS 4 (NaN = the role's base).
// Curve-based roles keep the site's proportion to the base; a physical spring is the same
// everywhere, as on the real OS. speedScaled = false keeps sites that ignore Speed today fixed.
function siteDuration(r, ms, speedScaled) {
    if (r.spring) return speedScaled ? r.duration : r.ms;
    const site = isNaN(ms) ? r.base : ms;
    return Math.round(site / r.base * (speedScaled ? r.duration : r.ms));
}

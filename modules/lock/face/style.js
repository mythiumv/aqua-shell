.pragma library

// Pure JS, no imports: this file is copied as-is to the greeter folders.

var DEFAULTS = {
    clock: { font: "Adwaita Sans", weight: 700, scale: 1.0, color: "white", h24: true, stacked: false, date: true, dateFormat: "dddd, d MMMM", offset: 0 },
    surface: "frosted", radius: 17, borderWidth: 1, borderOpacity: 0.18, grain: false,
    accentFrom: "custom", accent: "#0a84ff",
    background: "image", shader: "drift",
    idleBlur: 1.0, typingBlur: 1.0, dim: 0.08, scrim: "off",
    layout: "centered",
    widgets: { clock: true, weather: false, media: true, status: true, greeting: false, power: true },
    greeting: "", powerShow: "always",
    password: "dots", error: "shake", handoff: "zoom",
    loginIdleSec: 20,
    weather: { unit: "c", hourly: false }
};

var ENUMS = {
    surface: ["frosted", "glass", "solid"],
    accentFrom: ["custom", "wallpaper"],
    background: ["image", "video", "shader"],
    shader: ["drift", "caustics"],
    scrim: ["off", "radial", "bottom"],
    layout: ["centered", "bottomLeft", "split"],
    powerShow: ["always", "hover"],
    password: ["dots", "underline", "pill", "pulse"],
    error: ["shake", "flash", "text"],
    handoff: ["zoom", "curtain", "dissolve", "fade"]
};

var RANGES = {
    radius: [0, 24], borderWidth: [0, 2], borderOpacity: [0, 1],
    idleBlur: [0, 1], typingBlur: [0, 1], dim: [0, 0.6], loginIdleSec: [0, 3600]
};
var CLOCK_RANGES = { weight: [100, 900], scale: [0.6, 1.6], offset: [-200, 200] };

function isObj(v) { return v !== null && typeof v === "object" && !Array.isArray(v); }
function isNum(v) { return typeof v === "number" && isFinite(v); }
function clamp(v, r) { return Math.min(r[1], Math.max(r[0], v)); }
function isHex(v) { return typeof v === "string" && /^#[0-9a-fA-F]{6}$/.test(v); }

// every key of `def` is checked by the type of its default; `ranges` / `enums` refine it
function mergeGroup(raw, def, ranges, enums) {
    var out = {};
    var src = isObj(raw) ? raw : {};
    for (var k in def) {
        var d = def[k], v = src[k];
        if (enums && enums[k]) out[k] = enums[k].indexOf(v) >= 0 ? v : d;
        else if (ranges && ranges[k]) out[k] = isNum(v) ? clamp(v, ranges[k]) : d;
        else if (typeof d === "boolean") out[k] = typeof v === "boolean" ? v : d;
        else if (typeof d === "string") out[k] = typeof v === "string" ? v : d;
        else out[k] = d;
    }
    return out;
}

function normalize(raw) {
    var src = isObj(raw) ? raw : {};
    var D = DEFAULTS;
    var out = mergeGroup(src, D, RANGES, ENUMS);
    if (!isHex(src.accent)) out.accent = D.accent;

    var c = mergeGroup(src.clock, D.clock, CLOCK_RANGES, null);
    var col = isObj(src.clock) ? src.clock.color : undefined;
    c.color = (col === "white" || col === "accent" || col === "wallpaper" || isHex(col)) ? col : D.clock.color;
    if (c.font === "") c.font = D.clock.font;
    if (c.dateFormat === "") c.dateFormat = D.clock.dateFormat;
    out.clock = c;

    out.widgets = mergeGroup(src.widgets, D.widgets, null, null);
    var w = mergeGroup(src.weather, D.weather, null, { unit: ["c", "f"] });
    out.weather = w;
    return out;
}

// returns a copy of raw with the dotted path replaced (new objects along the path)
function set(raw, path, value) {
    var root = isObj(raw) ? JSON.parse(JSON.stringify(raw)) : {};
    var parts = path.split(".");
    var node = root;
    for (var i = 0; i < parts.length - 1; i++) {
        if (!isObj(node[parts[i]])) node[parts[i]] = {};
        node = node[parts[i]];
    }
    node[parts[parts.length - 1]] = value;
    return root;
}

// QEasingCurve::Type integers, mirroring Theme.easing() (a .pragma library has no Easing enum)
var EASING_TYPES = { Linear: 0, InCubic: 5, OutCubic: 6, OutQuart: 10, InQuint: 13, OutBack: 34, BezierSpline: 45 };
function easingType(name) {
    return EASING_TYPES.hasOwnProperty(name) ? EASING_TYPES[name] : EASING_TYPES.Linear;
}

var MOTION_ROLES = ["open", "close", "fade", "fadeOut", "move", "resize", "press", "tint", "page"];

// per-role {duration, type, curve, overshoot} from Theme.m; durationFn(role) gives the ms
// (host passes M.siteDuration(r, NaN, true)); the face folder can't import motion.js itself
function motionTable(m, durationFn) {
    var out = {};
    for (var i = 0; i < MOTION_ROLES.length; i++) {
        var role = MOTION_ROLES[i];
        var r = (m && m[role]) || (m && m.open) || { kind: "qt", easing: "OutBack", curve: [], overshoot: 1.25, base: 1, ms: 300, duration: 300, spring: false };
        out[role] = {
            duration: Math.max(1, Math.round(durationFn(r))),
            type: r.kind === "qt" ? easingType(r.easing) : EASING_TYPES.BezierSpline,
            curve: r.curve || [],
            overshoot: r.overshoot === undefined ? 1.25 : r.overshoot
        };
    }
    return out;
}

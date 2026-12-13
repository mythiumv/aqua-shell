.pragma library

// Control Center tiles: sizes, layout and reordering; screen recorder arguments.

var SIZES = { connectivity: "tall", focus: "small", awake: "small", record: "small", power: "small", sound: "wide", lab: "wide", media: "wide" };
var HEIGHTS = { small: 74, tall: 158, wide: 72 };

// known ids only, each once (settings may come from an older or newer Aqua)
var DEFAULT = ["connectivity", "focus", "awake", "record", "power", "sound", "lab", "media"];

// a corrupt (non-list) setting falls back to the default layout; an empty list stays empty
function clean(ids) {
    if (!ids || typeof ids === "string" || typeof ids.length !== "number") return DEFAULT.slice();
    ids = Array.prototype.slice.call(ids);
    return ids.filter((id, i) => SIZES.hasOwnProperty(id) && ids.indexOf(id) === i);
}

// Two columns in order: small/tall into the shorter column (left on a tie), wide below both.
function ccLayout(ids, width, gap) {
    const col = (width - gap) / 2;
    const h = [0, 0];
    return ids.map(id => {
        const size = SIZES[id] || "small", th = HEIGHTS[size];
        if (size === "wide") {
            const y = Math.max(h[0], h[1]);
            h[0] = h[1] = y + th + gap;
            return { id: id, x: 0, y: y, w: width, h: th };
        }
        const c = h[1] < h[0] ? 1 : 0;
        const t = { id: id, x: c * (col + gap), y: h[c], w: col, h: th };
        h[c] += th + gap;
        return t;
    });
}

function ccMove(ids, id, toIndex) {
    const out = ids.slice();
    const from = out.indexOf(id);
    if (from < 0) return out;
    out.splice(from, 1);
    out.splice(Math.max(0, Math.min(toIndex, out.length)), 0, id);
    return out;
}

var RES = { "480": "854x480", "720": "1280x720", "1080": "1920x1080", "1440": "2560x1440" };
var FPS = [24, 30, 60, 120];
var CODECS = ["h264", "hevc", "av1"];

// gpu-screen-recorder arguments; anything unexpected falls back to the defaults.
// monitor: connector name of the screen to record (e.g. "DP-2"); otherwise gsr's first monitor
function recArgs(s, file, monitor) {
    const fps = FPS.indexOf(Number(s.recFps)) >= 0 ? Number(s.recFps) : 60;
    const codec = CODECS.indexOf(s.recCodec) >= 0 ? s.recCodec : "av1";
    const kbps = Math.round(Math.max(5, Math.min(150, Number(s.recMbps) || 40)) * 1000);
    const target = /^[A-Za-z0-9][A-Za-z0-9_-]*$/.test(String(monitor || "")) ? String(monitor) : "screen";
    return ["-w", target, "-s", RES[s.recRes] || RES["1080"], "-f", String(fps), "-k", codec, "-fm", "cfr",
        "-a", "default_output"]
        .concat(s.recAutoBitrate === false ? ["-bm", "cbr", "-q", String(kbps)] : ["-bm", "qp", "-q", "very_high"])
        .concat(["-o", file]);
}

function nearest(slots, cx, cy) {
    let best = null, bd = Infinity;
    for (const s of slots) {
        const d = Math.hypot(s.x + s.w / 2 - cx, s.y + s.h / 2 - cy);
        if (d < bd) { bd = d; best = s; }
    }
    return best;
}

// Where a dragged tile (centre cx, cy) goes. `ids` is the full saved order, `shown` the tiles on
// screen (media hides when nothing plays). A move only counts if, laid out again, the tile's new
// slot is the one nearest the pointer: otherwise mixed tile sizes make it flip back and forth.
function ccTarget(ids, shown, id, cx, cy, width, gap) {
    const t = nearest(ccLayout(shown, width, gap), cx, cy);
    if (!t || t.id === id) return ids;
    const next = ccMove(ids, id, ids.indexOf(t.id));
    const again = nearest(ccLayout(next.filter(i => shown.indexOf(i) >= 0), width, gap), cx, cy);
    return again && again.id === id ? next : ids;
}

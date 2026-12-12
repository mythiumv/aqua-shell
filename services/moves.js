.pragma library
.import "motion.js" as M

// Pure maths of the signature moves (docs/specs/2026-12-12-signature-moves-design.md).
// Params arrive from motion.js resolve(), already scaled by Speed / Extra smooth / Over-exaggerated.

// row index per tile id: rows by distinct top edge, top first
function rowsOf(slots) {
    const ys = [];
    for (const s of slots) if (ys.indexOf(s.y) < 0) ys.push(s.y);
    ys.sort((a, b) => a - b);
    const out = {};
    for (const s of slots) out[s.id] = ys.indexOf(s.y);
    return out;
}

// open delay of a row, after the panel passes the cascade's showAt
function staggerStart(row, c) { return row * (c.staggerMs || 0); }

// start pose and spring of row n (ColorOS form: scale and response step per row)
function rowStart(n, c) {
    const resp = c.spring.response + (c.responseStep || 0) * (n + 1);
    const kd = M.springToKD(resp, c.spring.ratio);
    return { scale: Math.max(0, c.fromScale - (c.scaleStep || 0) * n), y: c.fromY || 0,
             stiffness: kd.stiffness, damping: kd.damping };
}

// source rect → card rect at progress p (springs may overshoot past 1)
function morphRect(a, b, p) {
    const l = (u, v) => u + (v - u) * p;
    return { x: l(a.x, b.x), y: l(a.y, b.y), w: Math.max(1, l(a.w, b.w)), h: Math.max(1, l(a.h, b.h)), r: l(a.r, b.r) };
}

// first usable rect: the button clicked now, the last one clicked, the CC button
function pickSource(clicked, last, button) {
    for (const r of [clicked, last, button]) if (r && r.w > 0 && r.h > 0) return r;
    return null;
}

// a panel's params for a move: only when the panel lists it and the style has it
function moveOn(list, id, params) {
    return list && list.indexOf(id) >= 0 && params ? params : null;
}

// glass morph at progress p: the card's rect and radius (from the source's pill) and the
// content's opacity; null when there is no source or the move is off (plain pop)
function glassState(src, card, p, gm) {
    if (!src || !gm) return null;
    const from = { x: src.x, y: src.y, w: src.w, h: src.h, r: gm.radiusFrom === "pill" ? src.h / 2 : card.r };
    const g = morphRect(from, card, p);
    const at = gm.contentAt || 0;
    g.content = Math.max(0, Math.min(1, (p - at) / Math.max(0.001, 1 - at)));
    return g;
}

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
             response: resp, ratio: c.spring.ratio, stiffness: kd.stiffness, damping: kd.damping };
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

// cascade pose of row n, t ms after the panel started opening (past showAt) or closing, starting
// from `from` (the pose it had then). Opening: rows wait staggerMs·n, then spring to rest and
// fade in. Closing: every row at once back to its start pose, fading out (ColorOS hide has no stagger).
function cascadePose(n, c, opening, t, from) {
    if (!c) return { scale: 1, y: 0, opacity: 1, done: true };
    const r = rowStart(n, c);
    const delay = opening ? staggerStart(n, c) : 0;
    const s = Math.max(0, t - delay) / 1000;
    const fade = opening ? c.fade : c.fadeOut;
    const u = s > 0 ? M.springStep(s, r.response, r.ratio).x : 0;
    const a = s > 0 ? M.springStep(s, fade.response, fade.ratio).x : 0;
    const to = opening ? { scale: 1, y: 0, opacity: 1 } : { scale: r.scale, y: r.y, opacity: 0 };
    const l = (f, g, k) => f + (g - f) * k;
    const done = s >= Math.max(M.settleTime(r.response, r.ratio), M.settleTime(fade.response, fade.ratio));
    return done ? { scale: to.scale, y: to.y, opacity: to.opacity, done: true }
                : { scale: l(from.scale, to.scale, u), y: l(from.y, to.y, u),
                    opacity: Math.max(0, Math.min(1, l(from.opacity, to.opacity, a))), done: false };
}

// reveal backdrop at the CC's progress p: shown only on the CC's screen while the CC is shown
function backdropState(r, p, here, shown) {
    if (!r || !here || !shown) return { visible: false, dim: 0, blur: 0, scale: 1 };
    const q = Math.max(0, Math.min(1, p));
    return { visible: true, dim: r.dim * q, blur: r.blur ? q : 0, scale: 1 + ((r.backdropScale ?? 1) - 1) * q };
}

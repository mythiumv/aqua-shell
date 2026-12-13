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
    const done = s >= Math.max(settle(r.response, r.ratio), settle(fade.response, fade.ratio));
    return done ? { scale: to.scale, y: to.y, opacity: to.opacity, done: true }
                : { scale: l(from.scale, to.scale, u), y: l(from.y, to.y, u),
                    opacity: Math.max(0, Math.min(1, l(from.opacity, to.opacity, a))), done: false };
}

// reveal backdrop at the CC's progress p: shown only on the CC's screen while the CC is shown
function backdropState(r, p, here, shown, open) {
    if (!r || !here || !shown) return { visible: false, dim: 0, blur: 0, scale: 1, catches: false };
    const q = Math.max(0, Math.min(1, p));
    return { visible: true, dim: r.dim * q, blur: r.blur ? q : 0, scale: 1 + ((r.backdropScale ?? 1) - 1) * q,
             catches: !!open };   // click-through while closing
}

// settle times are costly (a 1 ms backwards scan); a cascade asks for the same few every frame
const _settleMemo = {};
function settle(response, ratio) {
    const k = response + "|" + ratio;
    return _settleMemo[k] ?? (_settleMemo[k] = M.settleTime(response, ratio));
}

// ms after the cascade starts opening when its last row (index rows-1) is at rest
function cascadeDoneAt(rows, c) {
    let end = 0;
    for (let n = 0; n < rows; n++) {
        const r = rowStart(n, c);
        end = Math.max(end, staggerStart(n, c) + 1000 * Math.max(settle(r.response, r.ratio), settle(c.fade.response, c.fade.ratio)));
    }
    return Math.ceil(end) + 1;
}

// morph origin for the CC on screen `screen`: the click that opened it if it was on this screen,
// else this screen's visible CC button (button rects are null while hidden), else none (plain pop)
function sourceFor(screen, clicked, clickedScreen, buttons) {
    return pickSource(clickedScreen === screen ? clicked : null, null, buttons ? buttons[screen] ?? null : null);
}

// ── island ──
function _smooth(x) { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x); }

// an island content layer's pose t ms after it was last shown/hidden, starting from `from` (its
// pose then). Shown: waits inStartMs, then sharpens in over inMs from inScale and blurPx. Hidden:
// waits pillOutDelayMs (the HyperOS pill empties after its card), then blurs away over outMs /
// pillOutMs towards outScale. A layer caught mid-move skips the wait and turns around from where
// it is. No move (c null): plain shown / hidden.
function contentPose(shown, t, c, from) {
    if (!c) return { opacity: shown ? 1 : 0, scale: 1, blur: 0, done: true };
    const blur = c.blurPx || 0;
    if (shown) {
        const fresh = from.opacity <= 0.001;
        const start = fresh ? { opacity: 0, scale: c.inScale ?? 1, blur: blur } : from;
        const k = _smooth((t - (fresh ? c.inStartMs || 0 : 0)) / Math.max(1, c.inMs));
        return { opacity: start.opacity + (1 - start.opacity) * k, scale: start.scale + (1 - start.scale) * k,
                 blur: start.blur * (1 - k), done: k >= 1 };
    }
    const settled = from.opacity >= 0.999;
    const ms = c.outMs ?? c.pillOutMs ?? 1;
    const k = _smooth((t - (settled ? c.pillOutDelayMs || 0 : 0)) / Math.max(1, ms));
    const end = { scale: c.outScale ?? 1, blur: blur };
    return { opacity: from.opacity * (1 - k), scale: from.scale + (end.scale - from.scale) * k,
             blur: from.blur + (end.blur - from.blur) * k, done: k >= 1 };
}

// ms after a mode change when every content layer is at rest
function contentDoneAt(c) {
    if (!c) return 0;
    return Math.max((c.inStartMs || 0) + (c.inMs || 0), (c.pillOutDelayMs || 0) + (c.outMs ?? c.pillOutMs ?? 0)) + 1;
}

// islandSplit card at progress p: from the pill's rect to `full` (x, w, h) sitting `gap` under the pill
function splitCard(pill, full, p, gap) {
    const m = morphRect(pill, { x: full.x, y: pill.y + pill.h + gap, w: full.w, h: full.h }, p);
    return { x: m.x, y: m.y, w: m.w, h: m.h };
}

// ms since t0 on the island's move clock; a stopped clock means long ago (every pose at rest)
function elapsed(running, now, t0) { return running ? now - t0 : Infinity; }

// the params an island pill layer moves with: the style's islandMorph, else the split's timing but
// only while the player opens / is open / closes (cardP = the card's progress), else none (plain)
function layerMove(morph, split, mode, cardP) {
    if (morph) return morph;
    return split && (mode === "player" || cardP > 0.002) ? split : null;
}

// ── rubber band (docs/research/2026-12-13-moves-lists.md) ──
// state { s, v, raw, held }: s = stretch px (+ = past the top), v px/s, raw = touchpad distance
// past the edge, held = a touchpad gesture holds it. Wheel dy > 0 = towards the top (Qt's sign).

// UIScrollView's stretch: (1 − 1/(x·c/d + 1))·d, signed
function rubber(x, d, c) {
    if (d <= 0 || x === 0) return 0;
    const a = Math.abs(x);
    return Math.sign(x) * (1 - 1 / (a * c / d + 1)) * d;
}
function rubberInv(y, d, c) {
    if (d <= 0 || y === 0) return 0;
    const a = Math.min(Math.abs(y), d - 1e-5);
    return Math.sign(y) * d * a / ((d - a) * c);
}

// launch velocity whose critically damped path from rest peaks at peakPx (peak = v / (λ·e))
function bandPeakV(peakPx, b) { return peakPx * Math.sqrt(b.spring.stiffness) * Math.E; }

function _bandState(s, v, raw, held) { return { s: s, v: v, raw: raw, held: held }; }

// advance the spring back to 0 by dt seconds (exact when critically damped)
function bandStep(st, dt, b) {
    if (st.held || (st.s === 0 && st.v === 0)) return st;
    const k = b.spring.stiffness, c = b.spring.damping;
    let s = st.s, v = st.v;
    if (b.spring.ratio === 1) {
        const l = Math.sqrt(k), c2 = v + l * s, e = Math.exp(-l * dt);
        s = (st.s + c2 * dt) * e;
        v = (c2 - l * (st.s + c2 * dt)) * e;
    } else {
        const n = Math.max(1, Math.ceil(dt * 480)), h = dt / n;
        for (let i = 0; i < n; i++) { v += (-k * s - c * v) * h; s += v * h; }
    }
    if (Math.abs(s) < 0.1 && Math.abs(v) < 5) { s = 0; v = 0; }
    return _bandState(s, v, 0, false);
}

// a wheel/touchpad event → { st, accepted }; declined events scroll the list as usual
function bandWheel(st, ev, b) {
    const pushTop = ev.atTop && ev.dy > 0, pushEnd = ev.atEnd && ev.dy < 0;
    const no = { st: st, accepted: false };
    if (ev.pixel) {
        // the gesture ended: let go, and let the list see the end too (it began the gesture)
        if (ev.dy === 0) return { st: st.held ? _bandState(st.s, 0, 0, false) : st, accepted: false };
        if (st.s === 0 && !st.held && !pushTop && !pushEnd) return no;
        const raw = st.held ? st.raw : rubberInv(st.s, ev.span, b.coeff);
        const nr = raw + ev.dy;
        if (raw !== 0 && Math.sign(nr) !== Math.sign(raw)) return { st: _bandState(0, 0, 0, false), accepted: true };
        return { st: _bandState(rubber(nr, ev.span, b.coeff), 0, nr, true), accepted: true };
    }
    if (ev.dy === 0) return no;
    const dir = ev.dy > 0 ? 1 : -1, notches = Math.abs(ev.dy) / 120;
    if (st.s !== 0 && Math.sign(st.s) !== dir) {   // pulling back: the stretch gives way first
        const s = Math.sign(st.s) * Math.max(0, Math.abs(st.s) - b.notchPeakPx * notches);
        return { st: _bandState(s, 0, 0, false), accepted: true };
    }
    if (!pushTop && !pushEnd && st.s === 0) return no;
    const cap = bandPeakV(b.maxPeak * ev.span, b);
    const v = Math.max(-cap, Math.min(cap, st.v + dir * bandPeakV(b.notchPeakPx, b) * notches));
    return { st: _bandState(st.s, v, 0, false), accepted: true };
}

// momentum hit an end at vy px/s (Flickable's sign: + = towards the end): the spring absorbs it
function bandAbsorb(st, vy, span, b) {
    if (st.held) return st;
    const cap = bandPeakV(b.maxPeak * span, b);
    return _bandState(st.s, Math.max(-cap, Math.min(cap, -vy)), 0, false);
}

// speed a fling of v0 px/s would still have after d px at Qt's deceleration (Qt stops it dead at
// the end instead; iOS carries what is left into the stretch)
function flingRemainder(v0, dec, d) {
    const r = v0 * v0 - 2 * dec * Math.abs(d);
    return r > 0 ? Math.sign(v0) * Math.sqrt(r) : 0;
}

// a wheel spin of n recent notches ran the list into an end (dir +1 = the top): it bounces
// sqrt(n) notches far (Qt eases a wheel scroll to a stop at the end, so there is no speed to keep)
function bandHit(st, n, dir, span, b) {
    if (st.held || n <= 0) return st;
    const cap = bandPeakV(b.maxPeak * span, b);
    return _bandState(st.s, dir * Math.min(cap, bandPeakV(b.notchPeakPx * Math.sqrt(n), b)), 0, false);
}

// notches the wheel spun towards dir (+1 = the top) in the last 300 ms; clicks = [{ t, dy }]
// (a hi-res wheel sends 1/8 notches, a tilt sends dy 0)
function spinNotches(clicks, now, dir) {
    let n = 0;
    for (const c of clicks) if (now - c.t < 300 && c.dy !== 0 && Math.sign(c.dy) === dir) n += Math.abs(c.dy) / 120;
    return n;
}

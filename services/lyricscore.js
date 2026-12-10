.pragma library
// Pure timing math for island lyrics. All times in seconds.
// lines: [{ t, end|null, text, words: [{ w, t, d }] }], sorted by t.

var GAP = 4;   // seconds without a line before the island shows the dots

// Song position now, from the last sync anchor { pos, rate, playing, receivedAt (ms) }.
function clockNow(a, nowMs) {
    if (!a) return 0;
    return a.playing ? a.pos + (nowMs - a.receivedAt) / 1000 * a.rate : a.pos;
}

// Index of the last line that has started at t, or -1 before the first.
function lineIndexAt(lines, t) {
    var lo = 0, hi = (lines ? lines.length : 0) - 1, found = -1;
    while (lo <= hi) {
        var mid = (lo + hi) >> 1;
        if (lines[mid].t <= t) { found = mid; lo = mid + 1; } else hi = mid - 1;
    }
    return found;
}

function lineEnd(lines, i) {
    var l = lines[i];
    if (l.end !== null && l.end !== undefined) return l.end;
    return i + 1 < lines.length ? lines[i + 1].t : l.t + 5;
}

function wordProgress(w, t) {
    if (t <= w.t) return 0;
    if (w.d <= 0) return 1;
    return Math.min(1, (t - w.t) / w.d);
}

// What the island shows at t: { current, next, gap }.
function view(lines, t) {
    var n = lines ? lines.length : 0;
    if (!n) return { current: -1, next: -1, gap: false };
    var i = lineIndexAt(lines, t);
    if (i < 0) return { current: -1, next: 0, gap: lines[0].t >= GAP };
    var next = i + 1 < n ? i + 1 : -1;
    if (next >= 0) {
        var e = lineEnd(lines, i);
        if (t >= e && lines[next].t - e >= GAP) return { current: -1, next: next, gap: true };
    }
    return { current: i, next: next, gap: false };
}

.pragma library

// Spotlight window rows: app id by prefix; titles only from 3 chars, so "co" doesn't hit "~/.config"
function windowMatches(w, q) {
    return w.appId.toLowerCase().startsWith(q) || (q.length >= 3 && w.title.toLowerCase().includes(q));
}

// keep the selection when rows change underneath it (titles update, an entry is deleted)
function clampSel(sel, count) { return Math.max(0, Math.min(sel, count - 1)) }

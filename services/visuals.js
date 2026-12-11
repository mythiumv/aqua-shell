.pragma library

// Phase 9 helpers: time-of-day tint, Wallhaven search URL and result checking.

// [hour, r, g, b, alpha] — interpolated, wrapping at midnight
var TINT = [
    [0,    0.05, 0.08, 0.25, 0.28],
    [5,    0.05, 0.08, 0.25, 0.24],
    [6.5,  1.00, 0.55, 0.25, 0.14],   // sunrise
    [8.5,  1.00, 0.70, 0.40, 0.00],
    [17.5, 1.00, 0.60, 0.30, 0.00],
    [19,   1.00, 0.45, 0.20, 0.16],   // sunset
    [20.5, 0.30, 0.15, 0.35, 0.18],   // dusk
    [22,   0.05, 0.08, 0.25, 0.26],
    [24,   0.05, 0.08, 0.25, 0.28]
];

function tint(hour) {
    const h = ((Number(hour) % 24) + 24) % 24;
    for (let i = 0; i < TINT.length - 1; i++) {
        const a = TINT[i], b = TINT[i + 1];
        if (h >= a[0] && h <= b[0]) {
            const t = (h - a[0]) / (b[0] - a[0]);
            const m = k => a[k] + (b[k] - a[k]) * t;
            return { r: m(1), g: m(2), b: m(3), a: Math.round(m(4) * 1000) / 1000 };
        }
    }
    return { r: 0, g: 0, b: 0, a: 0 };
}

var SORTINGS = ["toplist", "date_added", "random", "relevance", "views", "favorites"];

// o: { q, sorting, page, key, sketchy, nsfw } — sketchy/NSFW only with an API key
function searchUrl(o) {
    const sorting = SORTINGS.indexOf(o.sorting) >= 0 ? o.sorting : "toplist";
    const page = Math.max(1, Math.floor(Number(o.page)) || 1);
    const key = String(o.key || "").trim();
    const purity = "1" + (key && o.sketchy ? "1" : "0") + (key && o.nsfw ? "1" : "0");
    let u = "https://wallhaven.cc/api/v1/search?categories=111&purity=" + purity + "&sorting=" + sorting + "&page=" + page;
    const q = String(o.q || "").trim();
    if (q) u += "&q=" + encodeURIComponent(q);
    if (key) u += "&apikey=" + encodeURIComponent(key);
    return u;
}

// keeps only well-formed results hosted on wallhaven.cc
function parseResults(j) {
    if (!j || !Array.isArray(j.data)) return [];
    const host = (u, h) => typeof u === "string" && u.indexOf("https://" + h + "/") === 0;
    const out = [];
    for (const d of j.data) {
        if (!d || !/^[a-z0-9]+$/.test(d.id || "")) continue;
        if (!host(d.path, "w.wallhaven.cc") || !host(d.thumbs && d.thumbs.large, "th.wallhaven.cc")) continue;
        const ext = d.file_type === "image/png" ? "png" : "jpg";
        out.push({ id: d.id, thumb: d.thumbs.large, full: d.path, res: String(d.resolution || ""), ext: ext });
    }
    return out;
}

function fileName(item) { return "wallhaven-" + item.id + "." + item.ext; }

// Electron apps all register tray ids like "chrome_status_icon_1": the title tells them apart
function trayKey(item) { return item.title ? item.id + "|" + item.title : String(item.id); }

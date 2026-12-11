.pragma library

// Mission Control layout and Dock stack helpers.

// Windows in rows, all scaled by one factor (relative sizes stay), never above 1. Tries every row
// count and keeps the one that makes windows largest. Rows and windows are centred.
function grid(sizes, W, H, gap) {
    const n = sizes.length;
    if (!n) return [];
    const ok = v => isFinite(v) && v > 0;
    const s = sizes.map(z => ok(z.w) && ok(z.h) ? { w: z.w, h: z.h } : { w: 400, h: 300 });
    let best = null;
    for (let r = 1; r <= n; r++) {
        const per = Math.ceil(n / r);
        const rows = [];
        for (let i = 0; i < n; i += per) rows.push(s.slice(i, i + per).map((z, k) => ({ z: z, i: i + k })));
        let scale = Math.min(1, (H - gap * (rows.length - 1)) / rows.reduce((t, row) => t + Math.max(...row.map(e => e.z.h)), 0));
        for (const row of rows) scale = Math.min(scale, (W - gap * (row.length - 1)) / row.reduce((t, e) => t + e.z.w, 0));
        if (!best || scale > best.scale + 1e-9) best = { scale: scale, rows: rows };
    }
    const sc = Math.max(0.01, best.scale);
    const out = new Array(n);
    const heights = best.rows.map(row => Math.max(...row.map(e => e.z.h)) * sc);
    let y = (H - heights.reduce((a, b) => a + b, 0) - gap * (best.rows.length - 1)) / 2;
    best.rows.forEach((row, ri) => {
        let x = (W - row.reduce((t, e) => t + e.z.w * sc, 0) - gap * (row.length - 1)) / 2;
        for (const e of row) {
            const w = e.z.w * sc, h = e.z.h * sc;
            out[e.i] = { x: x, y: y + (heights[ri] - h) / 2, w: w, h: h };
            x += w + gap;
        }
        y += heights[ri] + gap;
    });
    return out;
}

var KINDS = {
    image: ["png", "jpg", "jpeg", "gif", "webp", "avif", "bmp", "svg", "heic", "jxl"],
    video: ["mp4", "mkv", "webm", "mov", "avi", "m4v"],
    audio: ["mp3", "flac", "ogg", "opus", "wav", "m4a", "aac"],
    pdf: ["pdf"],
    archive: ["zip", "7z", "rar", "tar", "gz", "xz", "zst", "bz2", "tgz"],
    text: ["txt", "md", "log", "json", "csv", "conf", "ini", "toml", "yaml", "yml"]
};
// Adwaita's own SVGs: always installed with GTK, whatever icon theme Qt resolves (or fails to)
var ADW = "file:///usr/share/icons/Adwaita/scalable/mimetypes/";
var ICONS = { image: "image-x-generic", video: "video-x-generic", audio: "audio-x-generic", pdf: "x-office-document",
              archive: "application-x-generic", text: "text-x-generic", file: "text-x-generic" };

function fileKind(name) {
    const dot = name.lastIndexOf(".");
    if (dot <= 0) return "file";
    const ext = name.slice(dot + 1).toLowerCase();
    for (const k in KINDS) if (KINDS[k].indexOf(ext) >= 0) return k;
    return "file";
}
function kindIcon(kind) { return ADW + (ICONS[kind] || "text-x-generic") + ".svg"; }

// find DIR -maxdepth 1 -type f -printf '%T@ %p\0' → newest 12 visible files
function parseRecent(text) {
    const out = [];
    for (const rec of String(text).split("\0")) {
        const sp = rec.indexOf(" ");
        if (sp <= 0) continue;
        const path = rec.slice(sp + 1);
        const name = path.slice(path.lastIndexOf("/") + 1);
        if (!name || name[0] === ".") continue;
        out.push({ t: Number(rec.slice(0, sp)), path: path, name: name });
    }
    out.sort((a, b) => b.t - a.t);
    return out.slice(0, 12).map(f => ({ path: f.path, name: f.name }));
}

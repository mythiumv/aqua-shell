.pragma library

// Island helpers: timer parsing/formatting, which apps hold a microphone open.

var UNITS = { h: 3600, hr: 3600, hrs: 3600, hour: 3600, hours: 3600,
              m: 60, min: 60, mins: 60, minute: 60, minutes: 60,
              s: 1, sec: 1, secs: 1, second: 1, seconds: 1 };

// "timer 10m", "10 min timer", "timer 1h30m", "timer 1:30", "timer 5" (minutes) → seconds, or null
function parseTimer(q) {
    const t = String(q).trim().toLowerCase();
    const m = /^timer\s+(.+)$/.exec(t) || /^(.+?)\s+timer$/.exec(t);
    if (!m) return null;
    const d = m[1].trim();
    let sec = null;
    let mm = /^(\d+):([0-5]\d)$/.exec(d);
    if (mm) sec = Number(mm[1]) * 60 + Number(mm[2]);
    else if (/^\d+$/.test(d)) sec = Number(d) * 60;
    else {
        const re = /(\d+)\s*([a-z]+)\s*/g;
        let used = 0, total = 0, p;
        while ((p = re.exec(d)) !== null) {
            if (!UNITS[p[2]]) return null;
            total += Number(p[1]) * UNITS[p[2]];
            used += p[0].length;
        }
        if (used !== d.length || used === 0) return null;
        sec = total;
    }
    return sec >= 1 && sec <= 86400 ? sec : null;
}

function fmtTimer(s) {
    const t = Math.max(0, Math.ceil(s));
    const h = Math.floor(t / 3600), m = Math.floor(t % 3600 / 60), sec = t % 60;
    const pad = n => (n < 10 ? "0" : "") + n;
    return h ? h + ":" + pad(m) + ":" + pad(sec) : m + ":" + pad(sec);
}

// pactl -f json list source-outputs / sources → names of apps recording a real input (not a monitor)
function micApps(outputs, sources) {
    if (!Array.isArray(outputs) || !Array.isArray(sources)) return [];
    const names = {};
    for (const s of sources) names[s.index] = s.name || "";
    const out = [];
    for (const o of outputs) {
        const src = names[o.source];
        if (src === undefined || src.endsWith(".monitor") || o.corked) continue;
        const app = (o.properties && o.properties["application.name"]) || "An app";
        if (out.indexOf(app) < 0) out.push(app);
    }
    return out;
}

function humanTimer(s) {
    const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = Math.round(s % 60);
    return [h ? h + " h" : "", m ? m + " min" : "", sec ? sec + " s" : ""].filter(x => x).join(" ");
}

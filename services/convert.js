.pragma library

// Spotlight conversions: "5 km to mi", "100 f in c", "0xff", "255 to bin"

// factor to the dimension's base unit
const UNITS = {
    mm: ["len", 0.001], cm: ["len", 0.01], m: ["len", 1], km: ["len", 1000],
    in: ["len", 0.0254], ft: ["len", 0.3048], yd: ["len", 0.9144], mi: ["len", 1609.344],
    g: ["mass", 1], kg: ["mass", 1000], lb: ["mass", 453.59237], oz: ["mass", 28.349523125],
    b: ["data", 1], kb: ["data", 1e3], mb: ["data", 1e6], gb: ["data", 1e9], tb: ["data", 1e12],
    "m/s": ["speed", 1], kmh: ["speed", 1 / 3.6], "km/h": ["speed", 1 / 3.6], mph: ["speed", 0.44704],
    c: ["temp"], f: ["temp"], k: ["temp"]
};

function toKelvin(v, u) { return u === "c" ? v + 273.15 : u === "f" ? (v - 32) * 5 / 9 + 273.15 : v }
function fromKelvin(v, u) { return u === "c" ? v - 273.15 : u === "f" ? (v - 273.15) * 9 / 5 + 32 : v }
function fmt(v) { return String(+v.toPrecision(6)) }

function convert(text) {
    const t = String(text).trim().toLowerCase();

    // 0x / 0b / 0o literal → decimal
    let m = t.match(/^0(?:x([0-9a-f]+)|b([01]+)|o([0-7]+))$/);
    if (m) {
        const v = m[1] ? parseInt(m[1], 16) : m[2] ? parseInt(m[2], 2) : parseInt(m[3], 8);
        return Number.isSafeInteger(v) ? { value: String(v), label: text.trim() + " → dec" } : null;
    }

    // integer → hex / bin / oct
    m = t.match(/^(\d+)\s*(?:to|in)\s+(hex|bin|oct)$/);
    if (m) {
        const n = parseInt(m[1], 10);
        if (!Number.isSafeInteger(n)) return null;
        const p = { hex: ["0x", 16], bin: ["0b", 2], oct: ["0o", 8] }[m[2]];
        return { value: p[0] + n.toString(p[1]), label: m[1] + " → " + m[2] };
    }

    m = t.match(/^(-?\d+(?:\.\d+)?)\s*([a-z/]+)\s+(?:to|in)\s+([a-z/]+)$/);
    if (!m) return null;
    const v = parseFloat(m[1]), a = UNITS[m[2]], b = UNITS[m[3]];
    if (!a || !b || a[0] !== b[0]) return null;
    const out = a[0] === "temp" ? fromKelvin(toKelvin(v, m[2]), m[3]) : v * a[1] / b[1];
    return { value: fmt(out), label: m[1] + " " + m[2] + " → " + m[3] };
}

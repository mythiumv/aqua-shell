.pragma library
// PipeWire configs for Audio Lab, each run as its own `pipewire -c` child (services/PwChild.qml):
//   micFx  — a mic effect: filter chain on the real mic → virtual source aqua_fx_mic
//   share  — Aqua Mic (aqua_mic): a virtual source that mixes the mic with the apps you pick
//   eq     — 10-band equalizer sink (aqua_eq) in front of the real output
// Built-in filter-graph nodes only (bq_*, linear, clamp, mult, mixer, sine): no LADSPA needed.

// ── SPA-JSON ──
function spa(v, ind) {
    ind = ind || "";
    const next = ind + "    ";
    if (Array.isArray(v)) return v.length ? "[\n" + v.map(x => next + spa(x, next)).join("\n") + "\n" + ind + "]" : "[ ]";
    if (v !== null && typeof v === "object")
        return "{\n" + Object.keys(v).map(k => next + key(k) + " = " + spa(v[k], next)).join("\n") + "\n" + ind + "}";
    if (typeof v === "number") return String(v);
    if (typeof v === "boolean") return v ? "true" : "false";
    return JSON.stringify(String(v));
}
function key(k) { return /^[A-Za-z0-9_.\-]+$/.test(k) ? k : JSON.stringify(k); }

function base(modules, objects) {
    const c = {
        "context.properties": { "log.level": 0 },
        "context.spa-libs": { "audio.convert.*": "audioconvert/libspa-audioconvert", "support.*": "support/libspa-support" },
        "context.modules": [
            { name: "libpipewire-module-rt", flags: ["ifexists", "nofail"] },
            { name: "libpipewire-module-protocol-native" },
            { name: "libpipewire-module-client-node" },
            { name: "libpipewire-module-adapter" }
        ].concat(modules || [])
    };
    if (objects) c["context.objects"] = objects;
    return Object.keys(c).map(k => k + " = " + spa(c[k])).join("\n") + "\n";
}

// ── mic effects ──
// steps run in order on the voice; hum/ring/tremolo add a sine source
//   { hp|lp: Hz }  { peak: Hz, q, gain: dB }  { drive: ×N }  { clip: ±level }
//   { hum: Hz, amp }  { ring: Hz }  { tremolo: Hz, depth: 0–1 }  { out: ×N }
var MIC_FX = {
    potato:     { label: "Potato", short: "Potato", about: "A cheap headset on a bad cable",
                  steps: [{ hp: 450 }, { hp: 450 }, { lp: 2600 }, { lp: 2600 }, { drive: 12 }, { clip: 0.4 }, { out: 1.6 }, { hum: 50, amp: 0.015 }] },
    microwave:  { label: "Soviet Microwave", short: "Microwave", about: "Talking through a 1982 microwave door",
                  steps: [{ hp: 600 }, { hp: 600 }, { lp: 2000 }, { lp: 2000 }, { peak: 1300, q: 6, gain: 14 }, { drive: 16 }, { clip: 0.3 },
                          { out: 1.8 }, { hum: 100, amp: 0.03 }] },
    walkie:     { label: "Walkie-Talkie", short: "Walkie", about: "Narrow, crushed and loud",
                  steps: [{ hp: 500 }, { hp: 500 }, { lp: 2800 }, { lp: 2800 }, { drive: 25 }, { clip: 0.25 }, { out: 2.4 }] },
    robot:      { label: "Robot", short: "Robot", about: "Ring-modulated, metallic",
                  steps: [{ hp: 150 }, { ring: 40 }, { peak: 1800, q: 3, gain: 6 }, { out: 1.4 }] },
    underwater: { label: "Underwater", short: "Water", about: "Muffled and wobbling",
                  steps: [{ lp: 380 }, { lp: 380 }, { drive: 2.5 }, { tremolo: 5, depth: 0.35 }, { out: 1.5 }] },
    phone:      { label: "Phone Call", short: "Phone", about: "A clean 2000s phone line",
                  steps: [{ hp: 300 }, { hp: 300 }, { lp: 3400 }, { lp: 3400 }, { drive: 3 }, { clip: 0.8 }, { out: 1.2 }] }
};
var MIC_FX_ORDER = ["potato", "microwave", "walkie", "robot", "underwater", "phone"];

// a step list → filter.graph { nodes, links, inputs, outputs }
function graph(steps) {
    const nodes = [], links = [];
    let n = 0, cur = null, first = null;
    const add = (label, control, inPort) => {
        const name = "n" + (n++);
        nodes.push(control ? { type: "builtin", name: name, label: label, control: control } : { type: "builtin", name: name, label: label });
        if (inPort !== undefined) {
            if (cur) links.push({ output: cur, input: name + ":" + inPort });
            else first = name + ":" + inPort;
        }
        return name;
    };
    for (const s of steps) {
        let name;
        if (s.hp !== undefined) name = add("bq_highpass", { Freq: s.hp }, "In");
        else if (s.lp !== undefined) name = add("bq_lowpass", { Freq: s.lp }, "In");
        else if (s.peak !== undefined) name = add("bq_peaking", { Freq: s.peak, Q: s.q, Gain: s.gain }, "In");
        else if (s.drive !== undefined) name = add("linear", { Mult: s.drive }, "In");
        else if (s.out !== undefined) name = add("linear", { Mult: s.out }, "In");
        else if (s.clip !== undefined) name = add("clamp", { Min: -s.clip, Max: s.clip }, "In");
        else if (s.hum !== undefined) {
            const sine = add("sine", { Freq: s.hum, Ampl: s.amp });
            name = add("mixer", { "Gain 1": 1.0, "Gain 2": 1.0 }, "In 1");
            links.push({ output: sine + ":Out", input: name + ":In 2" });
        } else if (s.ring !== undefined) {
            const sine = add("sine", { Freq: s.ring, Ampl: 1.0 });
            name = add("mult", null, "In 1");
            links.push({ output: sine + ":Out", input: name + ":In 2" });
        } else if (s.tremolo !== undefined) {
            // gain swings between 1 − depth and 1: sine·depth/2 + (1 − depth/2)
            const sine = add("sine", { Freq: s.tremolo, Ampl: s.depth / 2 });
            const off = add("linear", { Mult: 1.0, Add: 1 - s.depth / 2 });
            links.push({ output: sine + ":Out", input: off + ":In" });
            name = add("mult", null, "In 1");
            links.push({ output: off + ":Out", input: name + ":In 2" });
        } else continue;
        cur = name + ":Out";
    }
    return { nodes: nodes, links: links, inputs: [first], outputs: [cur] };
}

var FX_MIC = "aqua_fx_mic";
function micFx(mode, target) {
    const fx = MIC_FX[mode] || MIC_FX.potato;
    return base([{ name: "libpipewire-module-filter-chain", args: {
        "node.description": fx.label + " Mic",
        "media.name": fx.label + " Mic",
        "filter.graph": graph(fx.steps),
        "audio.position": ["MONO"],
        "capture.props": { "node.name": "aqua_fx_capture", "target.object": target, "node.passive": true, "node.dont-reconnect": true },
        "playback.props": { "node.name": FX_MIC, "media.class": "Audio/Source" }
    } }]);
}

// ── Aqua Mic: a loopback whose sink side (aqua_mic_in) mixes whatever is linked into it (the mic
// and the shared apps; services/audio-share.py makes the links) and whose source side is the mic
// apps hear. A plain null sink in context.objects would only exist inside the child process. ──
var SHARE_MIC = "aqua_mic";
var SHARE_IN = "aqua_mic_in";
function share() {
    return base([{ name: "libpipewire-module-loopback", args: {
        "node.description": "Aqua Mic",
        "audio.position": ["FL", "FR"],
        "capture.props": { "node.name": SHARE_IN, "node.description": "Aqua Mic (mix)", "media.class": "Audio/Sink",
                           "priority.session": 1, "priority.driver": 1 },
        "playback.props": { "node.name": SHARE_MIC, "node.description": "Aqua Mic", "media.class": "Audio/Source" }
    } }]);
}

// ── 10-band EQ ──
var EQ_NAME = "aqua_eq";
var EQ_FREQS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
var EQ_LABELS = ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"];
var EQ_MAX_DB = 12;
var EQ_PRESETS = {
    flat:       { label: "Flat", short: "Flat",          gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
    bass:       { label: "Bass Boost", short: "Bass",    gains: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0] },
    bassCut:    { label: "Bass Reducer", short: "Less Bass",  gains: [-6, -5, -4, -2, 0, 0, 0, 0, 0, 0] },
    treble:     { label: "Treble Boost", short: "Treble",  gains: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6] },
    vocal:      { label: "Vocal", short: "Vocal",         gains: [-2, -2, -1, 1, 3, 4, 4, 2, 0, -1] },
    rock:       { label: "Rock", short: "Rock",          gains: [5, 4, 2, 0, -1, -1, 1, 3, 4, 5] },
    pop:        { label: "Pop", short: "Pop",           gains: [-1, 1, 3, 4, 3, 0, -1, -1, 1, 2] },
    electronic: { label: "Electronic", short: "EDM",    gains: [5, 4, 1, 0, -2, 1, 0, 1, 4, 5] },
    classical:  { label: "Classical", short: "Classical",     gains: [5, 4, 3, 2, -1, -1, 0, 2, 3, 4] },
    loudness:   { label: "Loudness", short: "Loud",      gains: [6, 4, 0, 0, -2, 0, -1, -4, 4, 1] },
    footsteps:  { label: "FPS Footsteps", short: "Footsteps", gains: [-4, -3, -2, -1, 0, 2, 4, 5, 3, 0] }
};
var EQ_ORDER = ["flat", "bass", "bassCut", "treble", "vocal", "rock", "pop", "electronic", "classical", "loudness", "footsteps"];

// boosts get headroom taken off up front, so a +6 dB band doesn't clip
function preamp(gains) { return Math.pow(10, -Math.max(0, Math.max.apply(null, gains)) / 20); }
function eq(target, gains) {
    gains = gains || EQ_PRESETS.flat.gains;
    const nodes = [{ type: "builtin", name: "pre", label: "linear", control: { Mult: preamp(gains) } }];
    const links = [];
    EQ_FREQS.forEach((f, i) => {
        nodes.push({ type: "builtin", name: "eq" + (i + 1), label: "bq_peaking", control: { Freq: f, Q: 1.41, Gain: gains[i] || 0 } });
        links.push({ output: (i ? "eq" + i : "pre") + ":Out", input: "eq" + (i + 1) + ":In" });
    });
    return base([{ name: "libpipewire-module-filter-chain", args: {
        "node.description": "Aqua EQ",
        "media.name": "Aqua EQ",
        "filter.graph": { nodes: nodes, links: links, inputs: ["pre:In"], outputs: ["eq10:Out"] },
        "audio.position": ["FL", "FR"],
        "capture.props": { "node.name": EQ_NAME, "media.class": "Audio/Sink" },
        "playback.props": { "node.name": "aqua_eq_out", "target.object": target, "node.passive": true, "node.dont-reconnect": true }
    } }]);
}
// live update without restarting: pw-cli set-param <eq node id> Props <this>
function eqParams(gains) {
    const p = ["\"pre:Mult\" " + preamp(gains)];
    gains.forEach((g, i) => p.push("\"eq" + (i + 1) + ":Gain\" " + g));
    return "{ params = [ " + p.join(" ") + " ] }";
}
function presetOf(gains) {
    for (const id of EQ_ORDER) if (EQ_PRESETS[id].gains.every((g, i) => Math.abs(g - (gains[i] || 0)) < 0.05)) return id;
    return "custom";
}

import QtQuick
import QtTest

// Run: QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_riffboost.qml
TestCase {
    name: "RiffBoost"

    function readPlugin() {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../extras/riff-aqua-boost.js"), false);
        xhr.send();
        return xhr.responseText;
    }

    // Fake Riff renderer: four sliders, state.audioSettings and an audio engine whose
    // applySettings computes dryGain the way Riff 0.8.2 does.
    function load(settings, opts) {
        opts = opts || {};
        const s = Object.assign({ reverb: 0, distortion: 0, echo: 0, volume: 1 }, settings);
        const h = { sliders: {} };
        const defs = { "slider-reverb": [100, s.reverb], "slider-distortion": [100, s.distortion],
                       "slider-echo": [100, s.echo], "slider-gain": [200, Math.round(s.volume * 100)] };
        for (const id in defs) {
            if ((opts.missing || []).indexOf(id) >= 0) continue;
            const max = defs[id][0];
            const sl = { id: id, max: String(max), step: "1", value: String(Math.min(max, defs[id][1])), events: [] };
            sl.dispatchEvent = e => { sl.events.push(e.type); return true; };
            h.sliders[id] = sl;
        }
        h.document = { getElementById: id => h.sliders[id] || null };
        h.engine = {
            audioSettings: s,
            dryGain: { gain: { value: 1 } },
            applySettings: function (el) {
                const d = this.audioSettings.distortion;
                this.dryGain.gain.value = d > 0 ? 1 - (d / 100) * 0.4 : 1;
            }
        };
        h.originalApply = h.engine.applySettings;
        h.window = { state: { audioSettings: s }, audioEngine: h.engine };
        function FakeEvent(type) { this.type = type; }
        const fn = new Function("Riff", "plugin", "window", "document", "Event", readPlugin());
        h.api = fn({}, { file: "aqua-boost.js" }, h.window, h.document, FakeEvent);
        h.s = s;
        return h;
    }

    function test_raisesCaps() {
        const h = load({});
        for (const id in h.sliders) compare(h.sliders[id].max, "400", id);
    }

    function test_resyncsSavedBoost() {
        const h = load({ reverb: 300, volume: 3.5 });
        compare(h.sliders["slider-reverb"].value, "300");
        compare(h.sliders["slider-gain"].value, "350");
        compare(h.sliders["slider-reverb"].events, ["input"]);
        compare(h.sliders["slider-gain"].events, ["input"]);
    }

    function test_leavesNormalValuesAlone() {
        const h = load({ reverb: 40, distortion: 0, echo: 100, volume: 1 });
        for (const id in h.sliders) compare(h.sliders[id].events.length, 0, id);
    }

    function test_dryGainClamped() {
        const h = load({ distortion: 400 });
        h.window.audioEngine.applySettings({});
        compare(h.engine.dryGain.gain.value, 0);
        h.s.distortion = 50;
        h.window.audioEngine.applySettings({});
        fuzzyCompare(h.engine.dryGain.gain.value, 0.8, 1e-9);
    }

    function test_stopRestores() {
        const h = load({ reverb: 300, volume: 4 });
        h.sliders["slider-reverb"].events = [];
        h.sliders["slider-gain"].events = [];
        h.api.stop();
        compare(h.sliders["slider-reverb"].max, "100");
        compare(h.sliders["slider-distortion"].max, "100");
        compare(h.sliders["slider-echo"].max, "100");
        compare(h.sliders["slider-gain"].max, "200");
        compare(h.sliders["slider-reverb"].value, "100");
        compare(h.sliders["slider-gain"].value, "200");
        compare(h.sliders["slider-reverb"].events, ["input"]);
        compare(h.sliders["slider-gain"].events, ["input"]);
        verify(h.window.audioEngine.applySettings === h.originalApply);
    }

    function test_distortionStepsOfFive() {
        const h = load({});
        compare(h.sliders["slider-distortion"].step, "5");
        compare(h.sliders["slider-reverb"].step, "1");
        compare(h.sliders["slider-echo"].step, "1");
        compare(h.sliders["slider-gain"].step, "1");
        h.api.stop();
        compare(h.sliders["slider-distortion"].step, "1");
    }

    function test_missingSliderIsSkipped() {
        const h = load({ echo: 300 }, { missing: ["slider-echo"] });
        compare(h.sliders["slider-reverb"].max, "400");
        h.api.stop();
        compare(h.sliders["slider-reverb"].max, "100");
    }
}

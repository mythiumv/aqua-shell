import QtQuick
import QtTest

// Run: QML_XHR_ALLOW_FILE_READ=1 qmltestrunner -input tests/tst_riffplugin.qml
TestCase {
    name: "RiffPlugin"

    function readPlugin() {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../extras/riff-aqua-lyrics.js"), false);
        xhr.send();
        return xhr.responseText;
    }

    // Builds a fake Riff around the plugin. Returns handles for the test.
    function load(opts) {
        opts = opts || {};
        const h = { sent: [], status: 204, events: {}, intervals: [], audioListeners: {}, store: {} };
        h.audio = {
            currentTime: 10, playbackRate: 1, paused: false,
            addEventListener(n, cb) { (h.audioListeners[n] = h.audioListeners[n] || []).push(cb) },
            removeEventListener(n, cb) { h.audioListeners[n] = (h.audioListeners[n] || []).filter(f => f !== cb) }
        };
        h.track = opts.track || { id: "trk1", title: "Song", artist: "Artist" };
        h.window = {
            state: { currentTrack: h.track, syncedLyrics: opts.lyrics || [], isPlaying: true },
            getTrackCanonicalId: t => t.id
        };
        h.riff = {
            on(ev, cb) { (h.events[ev] = h.events[ev] || []).push(cb); return () => { h.events[ev] = h.events[ev].filter(f => f !== cb) } },
            audio: () => h.audio,
            getTrack: () => h.window.state.currentTrack,
            isPlaying: () => !h.audio.paused
        };
        h.fetch = (url, init) => {
            h.sent.push({ url: url, headers: init.headers, msg: JSON.parse(init.body) });
            const st = h.status;
            return Promise.resolve({ status: st, ok: st < 300 });
        };
        h.localStorage = { getItem: k => (k in h.store ? h.store[k] : null), setItem: (k, v) => { h.store[k] = String(v) } };
        if (opts.offsets) h.store["riff_lyrics_offsets"] = JSON.stringify(opts.offsets);
        const setI = (cb, ms) => { h.intervals.push(cb); return h.intervals.length };
        const clrI = id => { h.intervals[id - 1] = null };
        const fn = new Function("Riff", "plugin", "window", "fetch", "setInterval", "clearInterval", "localStorage", readPlugin());
        h.api = fn(h.riff, { file: "aqua-lyrics.js" }, h.window, h.fetch, setI, clrI, h.localStorage);
        h.fire = (ev, data) => (h.events[ev] || []).forEach(cb => cb(data));
        h.fireAudio = n => (h.audioListeners[n] || []).forEach(cb => cb({}));
        h.types = () => h.sent.map(s => s.msg.type);
        h.last = t => h.sent.filter(s => s.msg.type === t).pop()?.msg;
        return h;
    }

    readonly property var wordLyrics: [
        { time: 12, end: 14, text: "hello there", words: [{ word: "hello ", start: 12000, end: 12500 }, { word: "there", start: 12500, end: 13000 }] },
        { time: 15, text: "line two", words: [] },
        { time: 20, isGap: true, text: "" },
        { time: 30, text: "   " }
    ]

    function test_normalizeMsWords() {
        const h = load();
        const s = h.api.normalizeSheet(wordLyrics, h.track);
        compare(s.lines[0].words[0].t, 12);
        compare(s.lines[0].words[0].d, 0.5);
        compare(s.lines[0].words[0].w, "hello ");
    }
    function test_normalizeSecondsWords() {
        const h = load();
        const s = h.api.normalizeSheet([{ time: 5, text: "a b", words: [{ text: "a", time: 5, end: 5.4 }, { text: "b", startTime: 5.4, end: 6 }] }], h.track);
        compare(s.lines[0].words[1].t, 5.4);
        fuzzyCompare(s.lines[0].words[1].d, 0.6, 1e-9);
    }
    function test_normalizeWordWithoutEnd() {
        const h = load();
        const s = h.api.normalizeSheet([{ time: 5, end: 8, text: "a b", words: [{ word: "a", startTimeMs: 5000 }, { word: "b", startTimeMs: 6000 }] }], h.track);
        compare(s.lines[0].words[0].d, 1);       // next word start
        compare(s.lines[0].words[1].d, 2);       // line end
    }
    function test_normalizeDropsGapAndBlank() {
        const h = load();
        const s = h.api.normalizeSheet(wordLyrics, h.track);
        compare(s.lines.length, 2);
        compare(s.lines[1].text, "line two");
    }
    function test_normalizePlainIsNull() {
        const h = load();
        compare(h.api.normalizeSheet([{ time: -1, text: "plain" }], h.track), null);
        compare(h.api.normalizeSheet([], h.track), null);
        compare(h.api.normalizeSheet(null, h.track), null);
    }
    // line-only lyrics get estimated word timings, like Riff's own view
    function test_normalizeLineOnlyEstimatesWords() {
        const h = load();
        const s = h.api.normalizeSheet([{ time: 1, text: "hi wonderful world" }, { time: 4, text: "y", words: [{ word: "y" }] }], h.track);
        const w = s.lines[0].words;
        compare(w.length, 3);
        compare(w[0].t, 1);
        compare(w[0].w, "hi ");
        compare(w[2].w, "world");
        verify(w[1].d > w[0].d, "longer word gets more time");
        verify(w[1].t > w[0].t && w[2].t > w[1].t);
        verify(w[2].t + w[2].d <= 4 + 1e-9, "ends before the next line");
        compare(s.lines[1].words.length, 1);     // word without a start → estimated too
        compare(s.lines[0].end, null);
    }
    function test_estimateCapsLongLines() {
        const h = load();
        const s = h.api.normalizeSheet([{ time: 0, text: "short line" }, { time: 60, text: "after a long break" }], h.track);
        const w = s.lines[0].words;
        verify(w[1].t + w[1].d <= 9.5, "sung part capped, not stretched over the break");
    }
    function test_sheetSentOnTick() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        compare(h.types()[0], "sheet");
        compare(h.last("sheet").title, "Song");
    }
    function test_offsetApplied() {
        const h = load({ lyrics: wordLyrics, offsets: { trk1: 1.5 } });
        h.api.tick(); h.api.tick();
        compare(h.last("sync").pos, 11.5);
    }
    function test_customLyricsLead() {
        // Riff shows its user-edited lyrics 0.25 s early; match it
        const h = load({ lyrics: wordLyrics });
        h.window.state.isCustomLyrics = true;
        h.api.tick(); h.api.tick();
        compare(h.last("sync").pos, 10.25);
    }
    function test_offsetClamped() {
        const h = load({ lyrics: wordLyrics, offsets: { trk1: 99 } });
        h.api.tick(); h.api.tick();
        compare(h.last("sync").pos, 70);
    }
    function test_syncFields() {
        const h = load({ lyrics: wordLyrics });
        h.audio.playbackRate = 1.25; h.audio.paused = true;
        h.api.tick(); h.api.tick();
        const s = h.last("sync");
        compare(s.rate, 1.25);
        compare(s.playing, false);
        compare(s.id, h.last("sheet").id);
    }
    function test_trackChangeSendsClearFirst() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        h.window.state.currentTrack = { id: "trk2", title: "Next", artist: "B" };
        h.window.state.syncedLyrics = [];
        h.fire("trackchange", h.window.state.currentTrack);
        compare(h.types()[h.sent.length - 1], "clear");
        h.window.state.syncedLyrics = [{ time: 1, text: "new" }];
        h.api.tick();
        compare(h.last("sheet").title, "Next");
    }
    function test_staleLyricsIgnoredAfterTrackChange() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        h.window.state.currentTrack = { id: "trk2", title: "Next", artist: "B" };
        h.fire("trackchange", h.window.state.currentTrack);   // old lyrics still in state
        h.api.tick(); h.api.tick();
        compare(h.types().filter(t => t === "sheet").length, 1);   // only the first song's
        h.window.state.syncedLyrics = [{ time: 1, text: "new" }];
        h.api.tick();
        compare(h.last("sheet").title, "Next");
    }
    function test_replacedLyricsResendSheet() {
        const h = load({ lyrics: [{ time: 12, text: "hello there" }] });
        h.api.tick();
        const first = h.last("sheet").id;
        h.window.state.syncedLyrics = wordLyrics;
        h.api.tick();
        verify(h.last("sheet").id !== first);
        compare(h.last("sheet").lines[0].words.length, 2);
    }
    function test_noResendWhenUnchanged() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick(); h.api.tick(); h.api.tick();
        compare(h.types().filter(t => t === "sheet").length, 1);
    }
    function test_lyricsDisappearSendsClear() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        h.window.state.syncedLyrics = [];
        h.api.tick();
        compare(h.types()[h.sent.length - 1], "clear");
    }
    function test_seekSendsSync() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        const n = h.sent.length;
        h.audio.currentTime = 42;
        h.fireAudio("seeked");
        compare(h.sent.length, n + 1);
        compare(h.last("sync").pos, 42);
        h.fireAudio("ratechange"); h.fire("pause"); h.fire("play");
        compare(h.sent.length, n + 4);
    }
    function test_409ResendsSheet() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        h.status = 409;
        h.api.tick();                      // sends sync → 409
        h.status = 204;
        wait(20);                          // let the promise settle
        const t = h.types();
        compare(t.slice(-2).join(","), "sheet,sync");
    }
    function test_409LoopGuarded() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        h.status = 409;                    // listener keeps refusing (e.g. sheet too big)
        h.api.tick();
        wait(100);
        verify(h.sent.length <= 5, "sent " + h.sent.length + " messages");
    }
    function test_headerPresent() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        compare(h.sent[0].headers["X-Aqua-Lyrics"], "1");
        compare(h.sent[0].url, "http://127.0.0.1:47380/");
    }
    function test_stopSendsClear() {
        const h = load({ lyrics: wordLyrics });
        h.api.tick();
        h.api.stop();
        compare(h.types()[h.sent.length - 1], "clear");
        compare((h.audioListeners["seeked"] || []).length, 0);
        compare((h.events["trackchange"] || []).length, 0);
        compare(h.intervals.filter(f => f).length, 0);
    }
}

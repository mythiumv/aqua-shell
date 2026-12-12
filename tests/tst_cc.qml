import QtQuick
import QtTest
import "../services/cc.js" as CC

TestCase {
    name: "ControlCenter"
    readonly property var rec: ({ recRes: "1080", recFps: 60, recCodec: "av1", recAutoBitrate: true, recMbps: 40 })
    function pos(l) { return l.map(t => [t.id, t.x, t.y]) }

    function test_clean() { compare(CC.clean(["x", "focus", "focus", "sound"]), ["focus", "sound"]) }
    function test_cleanNotArray() { compare(CC.clean(undefined), CC.DEFAULT); compare(CC.clean("focus"), CC.DEFAULT); compare(CC.clean([]), []) }
    // settings come back from JsonAdapter as a Qt list, not a JS Array
    function test_cleanArrayLike() { compare(CC.clean({ length: 2, 0: "sound", 1: "focus" }), ["sound", "focus"]) }
    function test_layoutDefault() {
        compare(CC.ccLayout(["connectivity", "focus", "awake", "sound"], 312, 10), [
            { id: "connectivity", x: 0, y: 0, w: 151, h: 158 }, { id: "focus", x: 161, y: 0, w: 151, h: 74 },
            { id: "awake", x: 161, y: 84, w: 151, h: 74 }, { id: "sound", x: 0, y: 168, w: 312, h: 72 }])
    }
    function test_layoutShorterColumn() { compare(pos(CC.ccLayout(["focus", "awake", "record"], 312, 10)), [["focus", 0, 0], ["awake", 161, 0], ["record", 0, 84]]) }
    function test_layoutWideBelowBoth() { compare(pos(CC.ccLayout(["focus", "sound", "awake"], 312, 10)), [["focus", 0, 0], ["sound", 0, 84], ["awake", 0, 166]]) }
    function test_layoutEmpty() { compare(CC.ccLayout([], 312, 10), []) }
    function test_moveForward() { compare(CC.ccMove(["a", "b", "c"], "a", 2), ["b", "c", "a"]) }
    function test_moveBack() { compare(CC.ccMove(["a", "b", "c"], "c", 0), ["c", "a", "b"]) }
    function test_moveSame() { compare(CC.ccMove(["a", "b", "c"], "b", 1), ["a", "b", "c"]) }
    function test_moveUnknown() { compare(CC.ccMove(["a", "b"], "z", 0), ["a", "b"]) }
    // a drag target must be stable: dropping again at the same spot changes nothing (no flip-flop)
    function test_targetStable() {
        const orders = [["connectivity", "focus", "awake", "record", "power", "sound", "media"],
                        ["sound", "focus", "connectivity", "power", "media", "awake", "record"],
                        ["focus", "media", "awake", "connectivity", "sound", "record", "power"]];
        for (const ids of orders)
            for (const id of ids)
                for (let x = -20; x <= 330; x += 6)
                    for (let y = -20; y <= 480; y += 6) {
                        const once = CC.ccTarget(ids, ids, id, x, y, 312, 10);
                        const twice = CC.ccTarget(once, once, id, x, y, 312, 10);
                        if (JSON.stringify(once) !== JSON.stringify(twice))
                            fail(id + " at " + x + "," + y + " flips: " + once + " → " + twice);
                    }
    }
    function test_targetMoves() { compare(CC.ccTarget(["focus", "awake", "sound"], ["focus", "awake", "sound"], "focus", 236, 37, 312, 10), ["awake", "focus", "sound"]) }
    function test_targetHiddenMedia() {
        // media hidden (nothing playing): indices come from the full list, media keeps its place
        compare(CC.ccTarget(["focus", "media", "awake"], ["focus", "awake"], "awake", 75, 37, 312, 10), ["awake", "focus", "media"])
    }
    function test_recAuto() {
        compare(CC.recArgs(rec, "/v/a.mp4"), ["-w", "screen", "-s", "1920x1080", "-f", "60", "-k", "av1", "-fm", "cfr",
            "-a", "default_output", "-bm", "qp", "-q", "very_high", "-o", "/v/a.mp4"])
    }
    function test_recManual() {
        const s = Object.assign({}, rec, { recAutoBitrate: false, recCodec: "hevc", recRes: "720", recFps: 30 });
        compare(CC.recArgs(s, "/v/a.mp4"), ["-w", "screen", "-s", "1280x720", "-f", "30", "-k", "hevc", "-fm", "cfr",
            "-a", "default_output", "-bm", "cbr", "-q", "40000", "-o", "/v/a.mp4"])
    }
    function test_recMonitor() {
        compare(CC.recArgs(rec, "f", "DP-2")[1], "DP-2");
        compare(CC.recArgs(rec, "f", "HDMI-A-1")[1], "HDMI-A-1");
        compare(CC.recArgs(rec, "f", "")[1], "screen");
        compare(CC.recArgs(rec, "f", "-o /tmp/x")[1], "screen");
    }
    function test_recRes() {
        compare(CC.recArgs(Object.assign({}, rec, { recRes: "480" }), "f")[3], "854x480");
        compare(CC.recArgs(Object.assign({}, rec, { recRes: "1440" }), "f")[3], "2560x1440");
        compare(CC.recArgs(Object.assign({}, rec, { recRes: "weird" }), "f")[3], "1920x1080");
    }
    function test_recBadValuesFallBack() {
        const a = CC.recArgs(Object.assign({}, rec, { recFps: 999, recCodec: "x; rm", recMbps: -5 }), "f");
        compare(a[5], "60"); compare(a[7], "av1");
    }
}

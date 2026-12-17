import QtQuick
import QtTest
import "../modules/lock/face/style.js" as S
import "../services/motion.js" as M
import "../modules/lock/face"

TestCase {
    name: "LockStyle"

    function test_emptyIsDefaults() {
        compare(JSON.stringify(S.normalize({})), JSON.stringify(S.DEFAULTS));
        compare(JSON.stringify(S.normalize(undefined)), JSON.stringify(S.DEFAULTS));
    }

    function test_partialMerges() {
        const c = S.normalize({ clock: { stacked: true } }).clock;
        compare(c.stacked, true);
        compare(c.font, "Adwaita Sans");
    }

    function test_garbageFallsBackToDefaults() {
        const s = S.normalize({ surface: "neon", clock: { scale: 9, color: "#zzz" }, radius: -5, widgets: "x" });
        compare(s.surface, "frosted");
        compare(s.clock.scale, 1.6);
        compare(s.clock.color, "white");
        compare(s.radius, 0);
        compare(JSON.stringify(s.widgets), JSON.stringify(S.DEFAULTS.widgets));
    }

    function test_validHexAccepted() {
        compare(S.normalize({ clock: { color: "#aabbcc" }, accent: "#112233" }).clock.color, "#aabbcc");
        compare(S.normalize({ accent: "#112233" }).accent, "#112233");
    }

    function test_setReturnsCopy() {
        const raw = { clock: { font: "X" } };
        const n = S.set(raw, "clock.offset", 40);
        compare(n.clock.offset, 40);
        compare(n.clock.font, "X");
        compare(raw.clock.offset, undefined);
        verify(n !== raw && n.clock !== raw.clock);
    }

    function test_emptyFontFallsBack() {
        const c = S.normalize({ clock: { font: "", dateFormat: "" }, greeting: "" });
        compare(c.clock.font, "Adwaita Sans");
        compare(c.clock.dateFormat, "dddd, d MMMM");
        compare(S.normalize({ greeting: "" }).greeting, "");
    }

    function test_motionTableHasAllRoles() {
        const m = M.resolve("hyperos-4", { speed: 1 });
        const t = S.motionTable(m, (r) => M.siteDuration(r, NaN, true));
        const roles = ["open", "close", "fade", "fadeOut", "move", "resize", "press", "tint", "page"];
        for (const k of roles) {
            verify(t[k], k);
            verify(t[k].duration > 0 && t[k].duration === Math.floor(t[k].duration), k);
        }
        compare(Object.keys(t).length, 9);
    }

    function test_qtRoleKeepsEasing() {
        const m = M.resolve("hyperos-4", { speed: 1 });
        m.open = { kind: "qt", easing: "OutBack", curve: [], overshoot: 1.25, base: 300, ms: 300, duration: 300, spring: false };
        m.close = { kind: "curve", easing: "", curve: [0.2, 0, 0, 1, 1, 1], overshoot: 1, base: 200, ms: 200, duration: 200, spring: false };
        const t = S.motionTable(m, (r) => M.siteDuration(r, NaN, true));
        compare(t.open.type, Easing.OutBack);
        compare(t.close.type, Easing.BezierSpline);
    }

    function test_easingTypeMatchesQt() {
        compare(S.easingType("Linear"), Easing.Linear);
        compare(S.easingType("InCubic"), Easing.InCubic);
        compare(S.easingType("OutCubic"), Easing.OutCubic);
        compare(S.easingType("OutQuart"), Easing.OutQuart);
        compare(S.easingType("InQuint"), Easing.InQuint);
        compare(S.easingType("OutBack"), Easing.OutBack);
        compare(S.easingType("BezierSpline"), Easing.BezierSpline);
        compare(S.easingType("nope"), Easing.Linear);
    }

    Item { id: box; property real v: 0 }
    FaceAnim { id: anim; target: box; property: "v"; to: 1
        motion: S.motionTable(M.resolve("hyperos-4", { speed: 1 }), (r) => M.siteDuration(r, NaN, true)) }

    function test_faceAnimPlays() {
        box.v = 0;
        anim.restart();
        wait(anim.duration + 200);
        compare(box.v, 1);
    }
}

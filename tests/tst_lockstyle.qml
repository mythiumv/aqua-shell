import QtQuick
import QtTest
import "../modules/lock/face/style.js" as S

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
}

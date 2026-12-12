import QtQuick
import QtTest
import "../services/moves.js" as V
import "../services/motion.js" as M
import "../services/cc.js" as CC

TestCase {
    name: "Moves"

    function test_rowsOf() {
        const slots = CC.ccLayout(["connectivity", "focus", "awake", "sound"], 312, 10);
        compare(V.rowsOf(slots), { connectivity: 0, focus: 0, awake: 1, sound: 2 });
        compare(V.rowsOf([]), {});
    }
    function test_staggerOrdered() {
        const c = { staggerMs: 16 };
        compare([0, 1, 2, 3].map(r => V.staggerStart(r, c)), [0, 16, 32, 48]);
    }
    // ColorOS 17 QsModel: row n from 0.8 − 0.05n on response 0.3 + 0.05(n+1)
    function test_rowSpring() {
        const c = M.resolve("coloros-17", {}).moves.cascade;
        const r = V.rowStart(2, c), kd = M.springToKD(0.45, 0.75);
        verify(Math.abs(r.scale - 0.7) < 1e-9, r.scale);
        verify(Math.abs(r.stiffness - kd.stiffness) < 1e-6 && Math.abs(r.damping - kd.damping) < 1e-6);
        compare(r.y, -27);
        const s = V.rowStart(0, M.resolve("coloros-17", { speed: 1.35 }).moves.cascade);
        const ks = M.springToKD((0.3 + 0.05) * 1.35, 0.75);
        verify(Math.abs(s.stiffness - ks.stiffness) < 1e-6, "row springs follow Speed");
        compare(V.rowStart(20, c).scale, 0, "scale never negative");
    }
    function test_morphEnds() {
        const a = { x: 10, y: 4, w: 30, h: 24, r: 12 }, b = { x: 0, y: 0, w: 336, h: 400, r: 28 };
        compare(V.morphRect(a, b, 0), a);
        compare(V.morphRect(a, b, 1), b);
        const o = V.morphRect(a, b, 1.1);
        verify(o.w > 336 && o.h > 400, "overshoots past the card");
        verify(V.morphRect(a, b, -0.5).w >= 1 && V.morphRect(a, b, -0.5).h >= 1, "never collapses below 1 px");
    }
    // a panel takes part in a move only if it lists it AND the style has it (else today's motion)
    function test_moveOn() {
        compare(V.moveOn([], "cascade", { staggerMs: 1 }), null);
        compare(V.moveOn(["cascade"], "cascade", null), null);
        compare(V.moveOn(["reveal"], "cascade", { staggerMs: 1 }), null);
        compare(V.moveOn(["cascade"], "cascade", { staggerMs: 1 }), { staggerMs: 1 });
        compare(V.moveOn(undefined, "cascade", { staggerMs: 1 }), null);
    }
    // glass morph: the card grows out of the button's pill; content fades in from contentAt
    readonly property var gm: ({ contentAt: 0.35, radiusFrom: "pill" })
    readonly property var src: ({ x: 200, y: -2, w: 30, h: 24 })
    readonly property var card: ({ x: 0, y: 0, w: 336, h: 400, r: 28 })
    function test_morphStartsAtSource() {
        const g = V.glassState(src, card, 0, gm);
        compare([g.x, g.y, g.w, g.h, g.r], [200, -2, 30, 24, 12]);
        compare(g.content, 0);
        const e = V.glassState(src, card, 1, gm);
        compare([e.x, e.y, e.w, e.h, e.r, e.content], [0, 0, 336, 400, 28, 1]);
    }
    function test_noSourcePlainPop() {
        compare(V.glassState(null, card, 0.5, gm), null);
        compare(V.glassState(src, card, 0.5, null), null);
    }
    function test_contentFadesAt() {
        compare(V.glassState(src, card, 0.3, gm).content, 0);
        verify(Math.abs(V.glassState(src, card, 0.675, gm).content - 0.5) < 1e-9);
        compare(V.glassState(src, card, 1.08, gm).content, 1, "overshoot stays opaque");
    }
    // cascade: rows enter top first; reversing starts from wherever a tile is
    function startPose(row, c) { const r = V.rowStart(row, c); return { scale: r.scale, y: r.y, opacity: 0 } }
    function test_cascadeRowsInOrder() {
        const c = M.resolve("coloros-17", {}).moves.cascade;
        const o = [0, 1, 2].map(r => V.cascadePose(r, c, true, 40, startPose(r, c)).opacity);
        verify(o[0] > o[1] && o[1] > o[2], JSON.stringify(o));
        compare(V.cascadePose(2, c, true, 31, startPose(2, c)).opacity, 0, "row 2 waits 32 ms");
        const h = M.resolve("hyperos-4", {}).moves.cascade;
        const ys = [0, 1].map(r => V.cascadePose(r, h, true, 60, startPose(r, h)).y);
        verify(ys[0] > ys[1], "upper row lands first: " + ys);
    }
    function test_cascadeReverseMidway() {
        const c = M.resolve("coloros-17", {}).moves.cascade;
        const mid = V.cascadePose(1, c, true, 60, startPose(1, c));
        const closed = V.cascadePose(1, c, false, 3000, mid);
        compare(closed.opacity, 0);
        verify(Math.abs(closed.scale - startPose(1, c).scale) < 0.005 && closed.done);
        const back = V.cascadePose(1, c, true, 3000, V.cascadePose(1, c, false, 50, mid));
        verify(Math.abs(back.scale - 1) < 0.005 && Math.abs(back.y) < 0.2 && back.opacity > 0.995 && back.done, JSON.stringify(back));
    }
    function test_cascadeOffIsRest() {
        compare(V.cascadePose(3, null, true, 0, null), { scale: 1, y: 0, opacity: 1, done: true });
    }
    // reveal backdrop: dim / blur / shrink follow the CC's progress, only on its screen while shown
    readonly property var rv: ({ dim: 0.2, blur: true, backdropScale: 0.95 })
    function test_backdropDimFollowsProgress() {
        const h = V.backdropState(rv, 0.5, true, true);
        verify(h.visible); compare(h.dim, 0.1); compare(h.blur, 0.5);
        verify(Math.abs(h.scale - 0.975) < 1e-9);
        compare(V.backdropState(rv, 1.06, true, true).blur, 1, "spring overshoot clamps");
        compare(V.backdropState({ dim: 0.3, blur: false, backdropScale: 1 }, 1, true, true).blur, 0);
    }
    function test_backdropOnlyOnCcScreen() {
        compare(V.backdropState(null, 1, true, true).visible, false);
        compare(V.backdropState(rv, 1, false, true).visible, false, "other screen");
        compare(V.backdropState(rv, 0.4, true, false).visible, false, "CC hidden");
        compare(V.backdropState(rv, 0, true, true).dim, 0);
    }
    function test_pickSourceFallback() {
        const r = { x: 1, y: 2, w: 30, h: 24 }, z = { x: 5, y: 5, w: 0, h: 24 };
        compare(V.pickSource(r, null, null), r);
        compare(V.pickSource(null, z, r), r);
        compare(V.pickSource(undefined, undefined, z), null);
        compare(V.pickSource(null, null, null), null);
    }
}

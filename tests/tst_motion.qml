import QtQuick
import QtTest
import "../services/motion.js" as M

TestCase {
    name: "Motion"

    // evaluates one cubic Bézier segment of a Qt bezierCurve list at parameter s
    function seg(p0, c, s) {
        const m = 1 - s;
        return {
            x: m * m * m * p0.x + 3 * m * m * s * c[0] + 3 * m * s * s * c[2] + s * s * s * c[4],
            y: m * m * m * p0.y + 3 * m * m * s * c[1] + 3 * m * s * s * c[3] + s * s * s * c[5]
        };
    }

    // Qt must be able to play every spring curve (12+ segments hung / crashed the shell)
    Item {
        id: player
        property real v: 0
        property var curve: M.springToBezier(0.9, 0.35).curve
        Behavior on v { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: player.curve } }
    }
    function test_qtPlaysSpringCurve() {
        player.v = 1;
        tryCompare(player, "v", 1, 1000);
    }

    // the slow, very bouncy wiring-check preset from Phase 1, as a fixture
    function initTestCase() {
        const roles = {};
        for (const n of M.ROLES) roles[n] = { spring: { response: 0.9, ratio: 0.35 } };
        M.PRESETS.test = { os: "test", osLabel: "Test", version: "test", hidden: true, popFrom: 0.6,
                           roles: roles, hypr: {}, sources: ["fixture"],
                           moves: { cascade: { mode: "x", staggerMs: 30, spring: { response: 0.4, ratio: 0.8 } }, reveal: { dim: 0.3 } } };
        M.PRESETS["test-child"] = Object.assign({}, M.PRESETS.test, { extends: "test",
                           moves: { cascade: { staggerMs: 50 }, reveal: null } });
    }
    function cleanupTestCase() { delete M.PRESETS.test; delete M.PRESETS["test-child"]; }

    // ── Task 1: spring math ──
    function test_stepEnds() {
        compare(M.springStep(0, 0.5, 0.8).x, 0);
        verify(Math.abs(M.springStep(M.settleTime(0.5, 0.8), 0.5, 0.8).x - 1) < 0.005);
    }
    function test_overshootPeak() {
        const z = 0.5;
        let peak = 0;
        for (let i = 0; i <= 2000; i++) peak = Math.max(peak, M.springStep(i / 1000, 0.4, z).x);
        const want = 1 + Math.exp(-Math.PI * z / Math.sqrt(1 - z * z));
        verify(Math.abs(peak - want) < 0.002, "peak " + peak + " want " + want);
    }
    function test_critAndOver() {
        for (const z of [1.0, 1.3]) {
            for (let i = 0; i <= 3000; i++) verify(M.springStep(i / 1000, 0.5, z).x <= 1.0005);
            const T = M.settleTime(0.5, z);
            verify(T > 0 && T < 5, "settle " + T);
            verify(Math.abs(M.springStep(T, 0.5, z).x - 1) < 0.005);
        }
    }
    function test_kdRoundTrip() {
        const s = M.kdToSpring(300, 23.5);
        verify(Math.abs(s.response - 0.36276) < 1e-4, "response " + s.response);
        verify(Math.abs(s.ratio - 0.67839) < 1e-4, "ratio " + s.ratio);
        const kd = M.springToKD(s.response, s.ratio);
        verify(Math.abs(kd.stiffness - 300) < 1e-6);
        verify(Math.abs(kd.damping - 23.5) < 1e-6);
    }
    function test_bezierFit() {
        const b = M.springToBezier(0.5, 0.7);
        const c = b.curve, T = b.duration / 1000;
        compare(c.length % 6, 0);
        compare(c[c.length - 2], 1);
        compare(c[c.length - 1], 1);
        let p0 = { x: 0, y: 0 }, lastX = 0;
        for (let i = 0; i < c.length; i += 6) {
            const k = c.slice(i, i + 6);
            for (const x of [k[0], k[2], k[4]]) { verify(x >= lastX - 1e-9, "x non-decreasing"); lastX = x; }
            for (let j = 0; j <= 50; j++) {
                const p = seg(p0, k, j / 50);
                const want = M.springStep(p.x * T, 0.5, 0.7).x;
                verify(Math.abs(p.y - want) < 0.01, "fit error at u=" + p.x + ": " + p.y + " vs " + want);
            }
            p0 = { x: k[4], y: k[5] };
        }
    }
    // Qt's Easing.BezierSpline hangs or segfaults with 12+ segments (found 2026-12-12; 11 is fine)
    function test_bezierStaysUnderQtSegmentLimit() {
        for (const sp of [[0.9, 0.35], [0.5, 0.7], [0.3, 0.5], [0.4, 1.0], [0.55, 0.825]])
            verify(M.springToBezier(sp[0], sp[1]).curve.length / 6 <= 10, sp);
    }
    function fitError(resp, ratio) {
        const b = M.springToBezier(resp, ratio), c = b.curve, T = b.duration / 1000;
        let p0 = { x: 0, y: 0 }, worst = 0;
        for (let i = 0; i < c.length; i += 6) {
            const k = c.slice(i, i + 6);
            for (let j = 0; j <= 50; j++) {
                const p = seg(p0, k, j / 50);
                worst = Math.max(worst, Math.abs(p.y - M.springStep(p.x * T, resp, ratio).x));
            }
            p0 = { x: k[4], y: k[5] };
        }
        return worst;
    }
    function test_bezierFitBouncy() {
        for (const sp of [[0.9, 0.35], [0.3, 0.5], [0.4, 1.0], [0.55, 0.825], [0.5, 0.7]])
            verify(fitError(sp[0], sp[1]) < 0.01, sp + " error " + fitError(sp[0], sp[1]));
    }
    function test_bezierDurationIsSettle() {
        compare(M.springToBezier(0.5, 0.7).duration, Math.round(M.settleTime(0.5, 0.7) * 1000));
    }

    // ── Task 2: presets, catalog, resolve ──
    function curveMaxY(c) { let m = 0; for (let i = 1; i < c.length; i += 2) m = Math.max(m, c[i]); return m; }

    function test_presetIdFallback() {
        compare(M.presetId("hyperos-4"), "hyperos-4");
        for (const bad of ["nope-1", undefined, 42, '" os.execute', "", null, "constructor", "__proto__"])
            compare(M.presetId(bad), "hyperos-4", String(bad));
    }
    function test_everyPresetHasEveryRole() {
        compare(M.ROLES, ["open", "close", "fade", "fadeOut", "move", "resize", "press", "tint", "page"]);
        for (const id in M.PRESETS) {
            const p = M.PRESETS[id];
            for (const role of M.ROLES) {
                const d = p.roles[role];
                verify(d, id + " lacks " + role);
                const shapes = (d.qt !== undefined ? 1 : 0) + (d.bezier !== undefined ? 1 : 0) + (d.spring !== undefined ? 1 : 0);
                compare(shapes, 1, id + "." + role + " must have exactly one shape");
            }
            verify(p.roles.resize.physics || p.roles.resize.spring, id + ".resize needs physics");
        }
    }
    function test_catalogHidesTest() {
        const c = M.catalog();
        compare(c[0], { os: "aqua", label: "Aqua", versions: [{ id: "aqua-classic", label: "Classic" }] });
        verify(!c.some(o => o.os === "test"), "hidden presets stay out of the picker");
    }
    function test_classicIdentity() {
        const ease = { open: "OutBack", close: "InCubic", fade: "Linear", fadeOut: "InQuint", move: "OutCubic",
                       resize: "OutBack", press: "OutBack", tint: "Linear", page: "OutQuart" };
        for (const setting of [1.35, 1.0, 0.7]) for (const motionSmooth of [false, true]) for (const wild of [false, true]) {
            const smooth = motionSmooth && !wild;
            const speed = smooth ? 1.7 : setting;
            const m = M.resolve("aqua-classic", { speed: speed, smooth: smooth, wild: wild });
            const k = speed * (wild ? 1.7 : 1), tag = setting + "/" + motionSmooth + "/" + wild;
            compare(m.open.duration, Math.round(520 * k), tag);
            compare(m.move.duration, Math.round(340 * k), tag);
            compare(m.resize.duration, Math.round(520 * k), tag);
            compare(m.press.duration, Math.round(300 * k), tag);
            compare(m.close.duration, Math.round(200 * speed), tag);
            compare(m.fade.duration, Math.round(160 * speed), tag);
            compare(m.fadeOut.duration, Math.round(200 * speed), tag);
            compare(m.tint.duration, Math.round(160 * speed), tag);
            compare(m.page.duration, Math.round(1000 * speed), tag);
            compare(m.open.overshoot, wild ? 3.4 : smooth ? 0.5 : 1.25, tag);
            compare(m.open.popFrom, wild ? 0.35 : smooth ? 0.92 : 0.86, tag);
            compare(m.resize.stiffness, 300); compare(m.resize.damping, 23.5);
            for (const r of M.ROLES) { compare(m[r].kind, "qt", tag + r); compare(m[r].easing, ease[r], tag + r); }
        }
    }
    function test_springRoleResolves() {
        const m = M.resolve("test", { speed: 1, smooth: false, wild: false });
        compare(m.open.kind, "curve");
        verify(m.open.spring);
        compare(m.open.curve.length % 6, 0);
        compare(m.open.duration, M.springToBezier(0.9, 0.35).duration);
        verify(curveMaxY(m.open.curve) > 1.1, "test preset is bouncy");
        const s = M.resolve("test", { speed: 1.7, smooth: true, wild: false });
        verify(curveMaxY(s.open.curve) <= 1.0005, "smooth removes overshoot");
        const w = M.resolve("test", { speed: 1, smooth: false, wild: true });
        compare(w.open.curve, M.springToBezier(0.9, M.wildRatio(0.35)).curve);
    }
    // ── Task 3: Hyprland ──
    readonly property var leaves: ["windows", "windowsMove", "windowsIn", "layersIn", "windowsOut", "layersOut",
        "fadeIn", "fadeLayersIn", "fadeOut", "fadeLayersOut", "layers", "workspaces", "specialWorkspace"]
    function test_hyprLuaClassicEmpty() { compare(M.hyprLua("aqua-classic"), "") }
    function test_hyprLuaRejectsUnknown() { compare(M.hyprLua('x" os.execute("rm")'), "") }
    function test_hyprLuaTest() {
        const s = M.hyprLua("test");
        verify(s.startsWith("function()") && s.endsWith("end"));
        const k = Math.round(M.springToKD(0.9, 0.35).stiffness * 100) / 100;
        verify(s.indexOf('type = "spring", mass = 1, stiffness = ' + k + ",") > 0, s);
        for (const l of leaves) verify(s.indexOf('leaf = "' + l + '"') > 0, l);
        verify(s.indexOf("popin 60%") > 0);
        verify(s.indexOf('style = "slidevert"') > 0);
        verify(s.indexOf("os.") < 0 && s.indexOf("io.") < 0);
    }
    function test_hyprLuaClamp() {
        M.PRESETS.__clamp = { os: "x", osLabel: "X", version: "1", hidden: true, popFrom: 5, hypr: {}, sources: [],
            roles: { open: { spring: { response: 0.0001, ratio: 99 } }, close: { bezier: [9, 9, -9, -9], ms: 99999 },
                     fade: { bezier: [0, 0, 1, 1], ms: 1 }, fadeOut: { bezier: [0, 0, 1, 1], ms: 100 },
                     move: { spring: { response: 0.0001, ratio: 99 } }, resize: { spring: { response: 0.5, ratio: 0.8 } },
                     press: { spring: { response: 0.5, ratio: 0.8 } }, tint: { bezier: [0, 0, 1, 1], ms: 100 },
                     page: { spring: { response: 0.5, ratio: 0.8 } } } };
        const s = M.hyprLua("__clamp");
        delete M.PRESETS.__clamp;
        verify(s.indexOf("stiffness = 2000,") > 0, "stiffness clamped");
        verify(s.indexOf("damping = 200 ") > 0, "damping clamped");
        verify(s.indexOf("{1, 2}, {0, -1}") > 0, "bezier points clamped");
        verify(s.indexOf("speed = 20,") > 0 && s.indexOf("speed = 0.5,") > 0, "bezier speed clamped");
        verify(s.indexOf("popin 100%") > 0, "popin clamped");
    }
    function test_qtRolesNeedNoHypr() {
        for (const id in M.PRESETS) {
            if (!M.PRESETS[id].hypr) continue;
            for (const r of M.ROLES) verify(M.PRESETS[id].roles[r].qt === undefined, id + "." + r);
        }
    }

    // ── Task 4: per-site durations ──
    function test_siteDurationH4() {
        const r = M.resolve("aqua-classic", { speed: 1.35 }).press;
        compare(M.siteDuration(r, 260, true), Math.round(260 * 1.35));
        compare(M.siteDuration(r, NaN, true), Math.round(300 * 1.35));
    }
    function test_fixedSiteIgnoresSpeed() {
        const r = M.resolve("aqua-classic", { speed: 1.35 }).press;
        compare(M.siteDuration(r, 260, false), 260);
    }
    function test_siteDurationSpring() {
        const p = M.resolve("test", { speed: 1.35 }).press;
        compare(M.siteDuration(p, 260, true), p.duration);
        compare(M.siteDuration(p, 260, false), p.ms);
    }

    // Over-exaggerated already softens a spring; it must not also stretch its time (review #2)
    function test_wildSpringNotStretched() {
        const w = M.resolve("test", { speed: 1, wild: true });
        compare(w.open.duration, w.open.ms);
        verify(w.open.duration < 6000, "wild open " + w.open.duration);
    }
    // a spring curve must have settled when it ends: no visible jump onto the target (review #2)
    function test_wildCurvesEndSettled() {
        for (const resp of [0.3, 0.5, 0.9]) for (const ratio of [0.35, 0.6, 0.8]) {
            const w = M.resolve("test", { speed: 1, wild: true });
            M.PRESETS.test.roles.open = { spring: { response: resp, ratio: ratio } };
            const r = M.resolve("test", { speed: 1, wild: true }).open;
            const wildRatio = M.wildRatio(ratio);
            verify(Math.abs(M.springStep(r.ms / 1000, resp, wildRatio).x - 1) < 0.006, resp + "/" + ratio);
        }
        M.PRESETS.test.roles.open = { spring: { response: 0.9, ratio: 0.35 } };
    }

    // fades must never be springs: an underdamped fade would cross 0 early and hide a panel
    function test_fadesAreNotSprings() {
        for (const id in M.PRESETS) {
            if (id.indexOf("test") === 0) continue;
            for (const r of ["fade", "fadeOut"]) verify(!M.PRESETS[id].roles[r].spring, id + "." + r);
        }
    }
    function test_baseIsClassic() {
        compare(M.resolve("test", { speed: 1 }).open.base, M.PRESETS["aqua-classic"].roles.open.ms);
    }
    // ── Phase 2: real presets ──
    function near(a, b) { return Math.abs(a - b) < 1e-4; }
    function test_hyperosValues() {
        const h2 = M.PRESETS["hyperos-2"], h3 = M.PRESETS["hyperos-3"], h4 = M.PRESETS["hyperos-4"];
        verify(near(h2.roles.open.spring.ratio, 0.9) && near(h2.roles.open.spring.response, 2 * Math.PI / Math.sqrt(438.6)));
        compare(h2.roles.close.bezier, [1 / 3, 1, 2 / 3, 1]); compare(h2.roles.close.ms, 200);
        compare(h3.roles.close.spring, { response: 0.2, ratio: 0.95 });
        compare(h3.roles.open.spring, { response: 0.28, ratio: 0.8 });
        compare([h2.popFrom, h3.popFrom, h4.popFrom], [0.8, 0.85, 0.85]);
        verify(h2.hypr && h3.hypr && h4.hypr);
    }
    // presets with identical motion must say so in their sources
    function test_identicalPresetsDeclared() {
        const ids = Object.keys(M.PRESETS).filter(i => i.indexOf("test") !== 0);
        for (let i = 0; i < ids.length; i++) for (let j = i + 1; j < ids.length; j++) {
            const a = M.PRESETS[ids[i]], b = M.PRESETS[ids[j]];
            if (JSON.stringify(a.roles) !== JSON.stringify(b.roles) || a.popFrom !== b.popFrom) continue;
            // pass when one names the other, or both name the same base (oneui-5, oneui-6 → oneui-8)
            const base = p => (p.sources.join(" ").match(/same values as ([\w.-]+)/) || [])[1];
            verify(base(a) === ids[j] || base(b) === ids[i] || (base(a) && base(a) === base(b)), ids[j] + " = " + ids[i]);
        }
    }
    function test_hyprLuaAllPresets() {
        for (const id in M.PRESETS) {
            if (!M.PRESETS[id].hypr) continue;
            const s = M.hyprLua(id);
            for (const l of leaves) verify(s.indexOf('leaf = "' + l + '"') > 0, id + " " + l);
        }
    }
    function test_catalogHyperOS() {
        compare(M.catalog().find(o => o.os === "hyperos").versions.map(v => v.id), ["hyperos-2", "hyperos-3", "hyperos-4"]);
    }

    function test_iosValues() {
        compare(M.PRESETS["ios-27"].roles.open.spring, { response: 0.5, ratio: 0.7 });
        compare(M.PRESETS["ios-15"].roles.open.spring, { response: 0.55, ratio: 0.825 });
        compare(M.PRESETS["ios-18"].roles.move.spring, { response: 0.5, ratio: 1.0 });
        compare(M.PRESETS["ios-15"].roles.fade.bezier, [0.42, 0, 0.58, 1]);
        compare(M.PRESETS["ios-15"].roles.fade.ms, 250);
        compare([M.PRESETS["ios-15"].popFrom, M.PRESETS["ios-18"].popFrom, M.PRESETS["ios-27"].popFrom], [0.9, 0.9, 0.85]);
    }
    function test_catalogIOS() {
        compare(M.catalog().map(o => o.os).slice(0, 3), ["aqua", "hyperos", "ios"]);
        compare(M.catalog().find(o => o.os === "ios").versions.map(v => v.label), ["15", "18", "27"]);
    }

    // review #1: Hyprland blurs only pixels above 30 % alpha, so a panel's close fade must hold
    // solid while the close motion runs and play the preset's fade only at the end
    function test_fadeOutHeldUntilCloseEnds() {
        for (const id in M.PRESETS) for (const mods of [{}, { speed: 0.7 }, { smooth: true }, { wild: true }]) {
            const m = M.resolve(id, mods), f = m.fadeOut, tag = id + JSON.stringify(mods);
            verify(f.heldDuration >= m.close.duration, tag + " lasts as long as the close");
            if (f.kind === "qt") { compare(f.heldDuration, Math.max(m.close.duration, f.duration), tag); continue; }
            const hold = f.heldDuration - f.duration;
            if (hold <= 0) { compare(f.heldCurve, f.curve, tag); continue; }
            const h = hold / f.heldDuration;
            compare([f.heldCurve[1], f.heldCurve[3], f.heldCurve[5]], [0, 0, 0], tag + " holds");
            verify(Math.abs(f.heldCurve[4] - h) < 1e-4, tag + " hold ends at " + h);
            compare(f.heldCurve.length, f.curve.length + 6, tag);
            compare(f.heldCurve.slice(-2), [1, 1], tag);
        }
    }

    function test_colorosValues() {
        const c15 = M.PRESETS["coloros-15"], c17 = M.PRESETS["coloros-17"];
        compare(c17.roles.open.spring, { response: 0.3, ratio: 0.75 });
        compare(c17.roles.close.spring, { response: 0.2, ratio: 0.84 });
        compare(c17.roles.move.spring, { response: 0.35, ratio: 0.85 });
        compare(c15.roles.open.bezier, [0.3, 0, 0.1, 1]); compare(c15.roles.open.ms, 250);
        compare(c15.roles.close.bezier, [0.3, 0, 1, 1]); compare(c15.roles.close.ms, 150);
        compare([c15.popFrom, M.PRESETS["coloros-16"].popFrom, c17.popFrom], [0.8, 0.8, 0.8]);
        compare(M.catalog().find(o => o.os === "coloros").versions.map(v => v.label), ["15", "16", "17"]);
    }

    function test_oneuiValues() {
        const o = M.PRESETS["oneui-8"];
        compare(o.roles.open.bezier, [0.22, 0.25, 0, 1]); compare(o.roles.open.ms, 350);
        compare(o.roles.close.bezier, [0.33, 0, 0.67, 1]); compare(o.roles.close.ms, 200);
        compare(o.roles.page.bezier, [0.22, 0.5, 0, 1]); compare(o.roles.page.ms, 450);
        compare(o.roles.press.bezier, [0, 0, 1, 1]); compare(o.roles.press.ms, 100);
        // sesl_dialog_exit alpha has no interpolator → Android default AccelerateDecelerateInterpolator
        compare(o.roles.fadeOut.bezier, [0.37, 0, 0.63, 1]); compare(o.roles.fadeOut.ms, 100);
        compare(o.popFrom, 0.8);
        compare(M.catalog().find(c => c.os === "oneui").versions.map(v => v.label), ["5", "6", "7", "8", "9.5"]);
        for (const v of ["5", "6", "7", "9.5"])
            compare(JSON.stringify(M.PRESETS["oneui-" + v].roles), JSON.stringify(o.roles), v);
    }

    function test_originosTuned() {
        compare(["5", "6", "7"].map(v => M.PRESETS["originos-" + v].roles.open.spring.ratio), [0.9, 0.8, 0.72]);
        for (const v of ["5", "6", "7"]) verify(M.PRESETS["originos-" + v].sources[0].indexOf("tuned:") === 0, v);
        compare(M.catalog().map(o => o.os), ["aqua", "hyperos", "ios", "coloros", "originos", "oneui"]);
    }

    // ── signature moves ──
    function test_movesInherit() {
        const c = M.resolve("test-child", {}).moves;
        compare(c.cascade.mode, "x"); compare(c.cascade.staggerMs, 50);
        compare(c.cascade.spring.response, 0.4);
        verify(c.reveal === undefined, "child drops reveal");
        compare(M.resolve("test", {}).moves.reveal.dim, 0.3);
    }
    function test_movesScale() {
        const m = M.resolve("test", { speed: 1.35 }).moves.cascade;
        compare(m.staggerMs, Math.round(30 * 1.35));
        const kd = M.springToKD(0.4 * 1.35, 0.8);
        verify(Math.abs(m.spring.stiffness - kd.stiffness) < 1e-6 && Math.abs(m.spring.damping - kd.damping) < 1e-6);
        compare(M.resolve("test", { wild: true }).moves.cascade.spring.ratio, M.wildRatio(0.8));
        compare(M.resolve("test", { speed: 1.7, smooth: true }).moves.cascade.spring.ratio, 1);
        compare(M.resolve("test", {}).moves.cascade.spring.ratio, 0.8);
    }
    function test_classicNoMoves() { compare(M.resolve("aqua-classic", {}).moves, {}) }
    function test_moveIdsKnown() {
        for (const id in M.PRESETS) {
            const p = M.PRESETS[id];
            if (p.extends) verify(M.PRESETS[p.extends] !== undefined, id + " extends " + p.extends);
            for (const k in (p.moves || {})) verify(M.MOVES.indexOf(k) >= 0, id + "." + k);
        }
    }
    // lists phase (docs/research/2026-12-13-moves-lists.md)
    function test_rubberBandValues() {
        const mv = (id, o) => M.resolve(id, o || {}).moves;
        const b = mv("ios-18").rubberBand;
        compare([b.coeff, b.spring.response, b.spring.ratio, b.notchPeakPx, b.maxPeak], [0.55, 0.575, 1, 18, 0.12]);
        compare(mv("ios-15").rubberBand.coeff, 0.55, "ios-15 inherits");
        compare(mv("ios-27").rubberBand.coeff, 0.55, "ios-27 inherits");
        for (const id of ["hyperos-4", "oneui-9.5", "coloros-17", "originos-7", "aqua-classic"])
            verify(!mv(id).rubberBand, id);
        verify(Math.abs(mv("ios-18", { speed: 2 }).rubberBand.spring.response - 1.15) < 1e-9);
    }
    // island phase (docs/research/2026-12-12-moves-island.md)
    function test_islandMovesValues() {
        const mv = id => M.resolve(id, {}).moves;
        const i = mv("ios-18").islandMorph;
        compare([i.spring.response, i.spring.ratio, i.outMs, i.outScale, i.inStartMs, i.inMs, i.inScale, i.blurPx], [0.4, 0.86, 100, 1.2, 100, 130, 0.9, 8]);
        compare(mv("ios-27").islandMorph.inMs, 130, "ios-27 inherits");
        verify(!mv("ios-15").islandMorph, "iOS 15 has no Dynamic Island");
        const o = mv("originos-6").islandMorph;
        compare([o.spring.response, o.spring.ratio, o.outMs, o.inStartMs, o.inMs, o.inScale], [0.2, 1, 40, 90, 110, 0.95]);
        compare(mv("originos-5").islandMorph.outMs, 40); compare(mv("originos-7").islandMorph.outMs, 40);
        const h = mv("hyperos-3").islandSplit;
        compare([h.spring.response, h.spring.ratio, h.gap, h.pillOutDelayMs, h.pillOutMs, h.inStartMs, h.inMs, h.blurPx], [0.24, 0.95, 6, 170, 200, 0, 130, 8]);
        compare(mv("hyperos-4").islandSplit.gap, 6, "hyperos-4 inherits");
        verify(!mv("hyperos-2").islandSplit, "HyperIsland arrived with HyperOS 3");
        const u = mv("oneui-9.5").islandSplit;
        compare([u.spring.response, u.spring.ratio, u.pillOutDelayMs, u.pillOutMs, u.inStartMs, u.inMs, u.blurPx], [0.28, 1, 0, 33, 130, 130, 0]);
        verify(!mv("oneui-8").islandSplit && !mv("oneui-8").islandMorph);
        verify(!mv("coloros-17").islandMorph && !mv("coloros-17").islandSplit);
        verify(!mv("aqua-classic").islandMorph && !mv("aqua-classic").islandSplit);
    }
    function test_movesValues() {
        const c = M.PRESETS["coloros-17"].moves.cascade;
        compare([c.fromScale, c.scaleStep, c.fromY, c.responseStep, c.staggerMs, c.showAt], [0.8, 0.05, -27, 0.05, 16, 0.86]);
        compare(c.spring, { response: 0.3, ratio: 0.75 });
        const g = M.resolve("ios-27", {}).moves;
        compare(g.glassMorph.contentAt, 0.35); compare(g.glassMorph.radiusFrom, "pill");
        verify(g.cascade === undefined, "ios-27 drops cascade"); compare(g.reveal.backdropScale, 0.95);
        compare(M.resolve("hyperos-4", {}).moves.reveal, { dim: 0.2, blur: true, backdropScale: 1 });
        compare(M.resolve("hyperos-4", {}).moves.cascade.staggerMs, 25);
        compare(Object.keys(M.resolve("oneui-8", {}).moves), ["reveal"]);
    }

    function test_baseIsH4() {
        compare(M.resolve("test", { speed: 1 }).press.base, 300);
        compare(M.resolve("test", { speed: 1 }).page.base, 1000);
    }
}

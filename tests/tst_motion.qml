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

    // ── Task 1: spring math ──
    function test_stepEnds() {
        compare(M.springStep(0, 0.5, 0.8).x, 0);
        verify(Math.abs(M.springStep(M.settleTime(0.5, 0.8), 0.5, 0.8).x - 1) < 0.001);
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
            verify(Math.abs(M.springStep(T, 0.5, z).x - 1) < 0.001);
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
    function test_bezierDurationIsSettle() {
        compare(M.springToBezier(0.5, 0.7).duration, Math.round(M.settleTime(0.5, 0.7) * 1000));
    }
}

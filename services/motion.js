.pragma library

// Motion presets: each phone OS's animation feel as data, plus the spring math that turns a real
// spring (response + damping ratio, the way Apple and Xiaomi publish them) into something Qt and
// Hyprland can play. Pure: no QML imports, unit-tested in tests/tst_motion.qml.

// ── Spring math (mass 1) ──

// unit step response of a damped spring at t seconds: position x (0 → 1) and velocity v
function springStep(t, response, ratio) {
    const w0 = 2 * Math.PI / response, z = ratio;
    if (t <= 0) return { x: 0, v: 0 };
    if (Math.abs(z - 1) < 1e-6) {
        const e = Math.exp(-w0 * t);
        return { x: 1 - e * (1 + w0 * t), v: w0 * w0 * t * e };
    }
    if (z < 1) {
        const wd = w0 * Math.sqrt(1 - z * z), e = Math.exp(-z * w0 * t);
        return {
            x: 1 - e * (Math.cos(wd * t) + (z * w0 / wd) * Math.sin(wd * t)),
            v: e * (w0 * w0 / wd) * Math.sin(wd * t)
        };
    }
    const s = Math.sqrt(z * z - 1), r1 = -w0 * (z - s), r2 = -w0 * (z + s);
    const e1 = Math.exp(r1 * t), e2 = Math.exp(r2 * t);
    return { x: 1 + (r2 * e1 - r1 * e2) / (r1 - r2), v: r1 * r2 * (e1 - e2) / (r1 - r2) };
}

// first time after which the spring stays within 0.1 % of the target (and nearly still)
function settleTime(response, ratio) {
    const w0 = 2 * Math.PI / response;
    const decay = ratio < 1 ? ratio * w0 : w0 * (ratio - Math.sqrt(Math.max(0, ratio * ratio - 1)));
    const horizon = Math.min(5, 10 / Math.max(decay, 1e-3));
    for (let t = horizon; t > 0; t -= 0.001) {
        const p = springStep(t, response, ratio);
        if (Math.abs(p.x - 1) >= 0.001 || Math.abs(p.v) >= 0.01) return Math.min(horizon, t + 0.001);
    }
    return 0.001;
}

function r5(n) { return Math.round(n * 1e5) / 1e5; }

// the spring as a Qt easing.bezierCurve (12 Hermite segments) over its settle duration
function springToBezier(response, ratio) {
    const T = settleTime(response, ratio), N = 12, h = 1 / N, curve = [];
    let u0 = 0, p0 = springStep(0, response, ratio);
    for (let i = 1; i <= N; i++) {
        const u1 = i * h, p1 = springStep(u1 * T, response, ratio);
        const y0 = p0.x, d0 = p0.v * T, y1 = i === N ? 1 : p1.x, d1 = p1.v * T;
        curve.push(r5(u0 + h / 3), r5(y0 + h / 3 * d0), r5(u1 - h / 3), r5(y1 - h / 3 * d1),
                   i === N ? 1 : r5(u1), i === N ? 1 : r5(y1));
        u0 = u1; p0 = p1;
    }
    return { duration: Math.round(T * 1000), curve: curve };
}

function springToKD(response, ratio) {
    const w0 = 2 * Math.PI / response;
    return { stiffness: w0 * w0, damping: 2 * ratio * w0 };
}

function kdToSpring(stiffness, damping) {
    const w0 = Math.sqrt(stiffness);
    return { response: 2 * Math.PI / w0, ratio: damping / (2 * w0) };
}

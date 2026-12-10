import QtQuick

// Spring physics for the Liquid island (Fun). Runs only while something moves.
//  Pull down → the island stretches into a teardrop (rubber-banded), its neck thinning.
//  Pull past `tearAt` → a droplet tears off and follows the pointer; the island jellies back.
//  Let go → the droplet is pulled home, gets swallowed, and the island wobbles.
Item {
    id: sim
    width: 0; height: 0

    // inputs
    property real cx: 0            // pill centre / size (window px)
    property real cy: 0
    property real pw: 128
    property real ph: 26
    property real areaW: 480       // drawable area, to keep the droplet inside
    property real areaH: 460
    property bool dragging: false
    property real tx: 0            // drag translation
    property real ty: 0
    property real tearAt: 150

    // outputs
    property bool attached: true
    property real s: 0             // tail length (px below the pill)
    property real bx: 0            // tail tip sideways offset
    property real dx: 0            // droplet
    property real dy: 0
    property real dr: 0
    property real jw: 0            // jelly: extra width / height of the pill
    property real jh: 0
    readonly property real tipR: 12 * (1 - 0.15 * Math.min(1, s / tearAt))
    readonly property bool busy: anim.running

    // velocities
    property real sv: 0
    property real bxv: 0
    property real dvx: 0
    property real dvy: 0
    property real drv: 0
    property real jwv: 0
    property real jhv: 0

    signal swallowed()

    function rubber(v, r) { return r * (1 - Math.exp(-Math.max(0, v) / r)) }
    // damped spring step: x'' = -k (x - target) - c x'
    function spring(x, v, target, k, zeta, dt) {
        const c = 2 * zeta * Math.sqrt(k);
        v += (-k * (x - target) - c * v) * dt;
        return [x + v * dt, v];
    }

    function kick() { if (!anim.running) anim.start() }
    onDraggingChanged: kick()
    onTxChanged: kick()
    onTyChanged: kick()

    FrameAnimation {
        id: anim
        onTriggered: sim.step(Math.min(frameTime, 1 / 30))
    }

    function step(frameDt) {
        const n = Math.max(1, Math.ceil(frameDt / (1 / 240)));
        const dt = frameDt / n;
        const bottom = cy + ph / 2;
        for (let i = 0; i < n; i++) {
            let r;
            if (attached) {
                const pull = dragging ? Math.max(0, ty) : 0;
                if (dragging && pull > tearAt) {
                    // tear: the droplet leaves from the tail tip with the tail's momentum
                    attached = false;
                    dx = cx + bx; dy = bottom + s - tipR; dr = tipR;
                    dvx = bxv; dvy = sv; drv = 0;
                    jhv -= 260; jwv += 180;            // the island recoils
                } else {
                    const target = dragging ? rubber(pull, 210) : 0;
                    r = spring(s, sv, target, dragging ? 900 : 300, dragging ? 0.9 : 0.22, dt); s = r[0]; sv = r[1];
                    r = spring(bx, bxv, dragging ? Math.max(-70, Math.min(70, tx * 0.4)) : 0, 500, dragging ? 0.9 : 0.3, dt); bx = r[0]; bxv = r[1];
                }
            }
            if (!attached) {
                // the tail snaps back like jelly
                r = spring(s, sv, 0, 320, 0.2, dt); s = r[0]; sv = r[1];
                r = spring(bx, bxv, 0, 320, 0.3, dt); bx = r[0]; bxv = r[1];
                // droplet: follows the pointer with a little lag, or is pulled home
                const hx = dragging ? cx + tx : cx;
                const hy = dragging ? bottom + Math.max(0, ty) - 10 : cy;
                const k = dragging ? 520 : 95;
                const z = dragging ? 0.75 : 0.5;
                r = spring(dx, dvx, hx, k, z, dt); dx = r[0]; dvx = r[1];
                r = spring(dy, dvy, hy, k, z, dt); dy = r[0]; dvy = r[1];
                r = spring(dr, drv, 12.5, 400, 0.4, dt); dr = r[0]; drv = r[1];
                dx = Math.max(dr + 1, Math.min(areaW - dr - 1, dx));
                dy = Math.max(dr + 1, Math.min(areaH - dr - 1, dy));
                // home: swallowed once its centre is inside the pill
                if (!dragging && Math.abs(dy - cy) < ph / 2 && Math.abs(dx - cx) < pw / 2 - dr * 0.5) {
                    const impact = Math.hypot(dvx, dvy);
                    attached = true;
                    dr = 0; drv = 0;
                    jwv += Math.min(500, impact * 0.55);   // splat sideways…
                    jhv += Math.min(260, impact * 0.3);    // …and puff up
                    sim.swallowed();
                }
            }
            // jelly: the pill narrows while stretched (volume-ish), then wobbles back
            const jwTarget = attached && dragging ? -Math.min(40, s * 0.28) : 0;
            r = spring(jw, jwv, jwTarget, 340, 0.18, dt); jw = r[0]; jwv = r[1];
            r = spring(jh, jhv, 0, 380, 0.18, dt); jh = r[0]; jhv = r[1];
        }
        const still = (v, e) => Math.abs(v) < e;
        if (!dragging && attached && still(s, 0.2) && still(sv, 2) && still(bx, 0.2) && still(bxv, 2)
                && still(jw, 0.15) && still(jwv, 2) && still(jh, 0.15) && still(jhv, 2)) {
            s = 0; sv = 0; bx = 0; bxv = 0; jw = 0; jwv = 0; jh = 0; jhv = 0;
            anim.stop();
        }
    }
}

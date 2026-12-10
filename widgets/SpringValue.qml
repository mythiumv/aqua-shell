import QtQuick
import qs.config

// A value that follows `target` with real spring physics (mass-spring-damper), like Hyprland's
// spring curves. Unlike a Behavior + easing, a new target mid-flight keeps the current velocity,
// so interrupted motion stays continuous. Ticks only while moving.
//   SpringValue { id: w; target: someWidth }   →   w.value
Item {
    id: sp
    width: 0; height: 0
    property real target: 0
    property real value: 0
    property real velocity: 0
    // defaults = Hyprland "hyperBounce" (k 300, d 23.5): ~5 % overshoot
    property real stiffness: 300
    property real damping: 23.5
    property real epsilon: 0.05

    // Settings: speed stretches time; Over-exaggerated keeps the reach but drops most of the damping
    readonly property real k: stiffness / (Theme.speed * Theme.speed) / (Theme.wild ? 1.6 : 1)
    readonly property real c: damping / Theme.speed * (Theme.wild ? 0.3 : 1) / (Theme.wild ? 1.26 : 1)

    property bool _ready: false
    Component.onCompleted: { value = target; _ready = true; }
    onTargetChanged: if (_ready && !anim.running) anim.start()

    // jump without animating (e.g. first layout)
    function snap() { anim.stop(); value = target; velocity = 0; }

    FrameAnimation {
        id: anim
        onTriggered: {
            const fdt = Math.min(frameTime, 1 / 30);
            const n = Math.max(1, Math.ceil(fdt / (1 / 240)));
            const dt = fdt / n;
            let x = sp.value, v = sp.velocity;
            for (let i = 0; i < n; i++) {
                v += (-sp.k * (x - sp.target) - sp.c * v) * dt;
                x += v * dt;
            }
            if (Math.abs(x - sp.target) < sp.epsilon && Math.abs(v) < sp.epsilon * 10) {
                x = sp.target; v = 0;
                stop();
            }
            sp.velocity = v;
            sp.value = x;
        }
    }
}

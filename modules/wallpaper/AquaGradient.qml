import QtQuick
import QtQuick.Shapes

// Original abstract "Aqua" wallpaper: soft glowing colour fields on deep navy.
// Every blob is a radial gradient fading to transparent, so edges are naturally soft.
Item {
    id: root
    layer.enabled: true   // render once, cache

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#060a1c" }
            GradientStop { position: 1; color: "#0b0719" }
        }
    }

    Glow { area: root; fx: 0.18; fy: 0.95; fr: 0.55; tint: "#1d4ed8" }
    Glow { area: root; fx: 0.55; fy: 1.00; fr: 0.45; tint: "#6d28d9" }
    Glow { area: root; fx: 0.92; fy: 0.92; fr: 0.38; tint: "#db2777"; strength: 0.7 }
    Glow { area: root; fx: 0.88; fy: 0.18; fr: 0.42; tint: "#0e7490"; strength: 0.65 }
    Glow { area: root; fx: 0.28; fy: 0.08; fr: 0.40; tint: "#1e3a8a"; strength: 0.6 }
    Glow { area: root; fx: 0.62; fy: 0.45; fr: 0.30; tint: "#4338ca"; strength: 0.35 }
}

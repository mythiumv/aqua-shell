import QtQuick
import qs.config

// Wraps a piece of UI so the Fun effects can apply to it:
//  - Classic Macintosh: 1-bit, greys dithered in chunky 2x2 cells, inverted to black ink on white
//  - Motion blur: smears along the measured motion while it moves (see Velocity.qml)
// Feed it motion in px/s (`motion`) and/or scale change per second (`zoomRate`, per axis).
Item {
    id: root
    property bool invertColors: true
    property vector2d motion: Qt.vector2d(0, 0)        // px / s
    property vector2d zoomRate: Qt.vector2d(0, 0)      // (Δscale / s) per axis
    property point zoomCenter: Qt.point(0.5, 0.5)      // uv
    // 1/60 s × shutter strength. 2 ≈ a 2-frame exposure: clearly visible but still readable.
    readonly property real shutter: (Theme.wild ? 2.6 : 2.0) / 60
    readonly property real maxSmear: Theme.wild ? 46 : 30      // px: longer streaks just turn to mush

    readonly property real _lin: Math.hypot(motion.x, motion.y) * shutter
    readonly property real _lk: _lin > maxSmear ? maxSmear / _lin : 1
    // radial smear in px at the farthest edge from the zoom centre
    readonly property real _zpx: Math.max(Math.abs(zoomRate.x) * width * Math.max(zoomCenter.x, 1 - zoomCenter.x),
                                          Math.abs(zoomRate.y) * height * Math.max(zoomCenter.y, 1 - zoomCenter.y)) * shutter
    readonly property real _zk: _zpx > maxSmear ? maxSmear / _zpx : 1
    readonly property vector2d dirUv: Qt.vector2d(width > 0 ? motion.x * shutter * _lk / width : 0, height > 0 ? motion.y * shutter * _lk / height : 0)
    readonly property vector2d zoomUv: Qt.vector2d(zoomRate.x * shutter * _zk, zoomRate.y * shutter * _zk)
    readonly property bool blurOn: Config.o.funMotionBlur && !Theme.classic
        && (Math.abs(dirUv.x * width) + Math.abs(dirUv.y * height) > 0.8
            || Math.abs(zoomUv.x * width) + Math.abs(zoomUv.y * height) > 0.8)

    layer.enabled: Theme.classic || blurOn
    layer.smooth: true
    layer.effect: Theme.classic ? classicFx : blurFx

    Component {
        id: classicFx
        ClassicFx { invertColors: root.invertColors }
    }
    Component {
        id: blurFx
        ShaderEffect {
            readonly property vector2d dir: root.dirUv
            readonly property vector2d zoom: root.zoomUv
            readonly property point center: root.zoomCenter
            // fade only along axes that actually smear, never wider than the smear itself
            readonly property vector2d edge: Qt.vector2d(
                Math.min(14, Math.abs(root.dirUv.x) * width + Math.abs(root.zoomUv.x) * width * 0.5) / Math.max(1, width),
                Math.min(14, Math.abs(root.dirUv.y) * height + Math.abs(root.zoomUv.y) * height * 0.5) / Math.max(1, height))
            fragmentShader: Qt.resolvedUrl("../shaders/motionblur.frag.qsb")
        }
    }
}

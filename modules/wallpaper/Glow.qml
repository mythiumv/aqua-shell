import QtQuick
import QtQuick.Shapes

// One soft radial glow for the Aqua wallpaper
Shape {
    id: g
    // position/size as fractions of the screen
    property Item area
    property real fx
    property real fy
    property real fr
    property color tint
    property real strength: 0.85
    readonly property real r: fr * Math.max(g.area.width, g.area.height)
    x: fx * g.area.width - r
    y: fy * g.area.height - r
    width: r * 2
    height: r * 2
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient {
            centerX: g.r; centerY: g.r; centerRadius: g.r
            focalX: g.r; focalY: g.r; focalRadius: 0
            GradientStop { position: 0.0; color: Qt.rgba(g.tint.r, g.tint.g, g.tint.b, g.strength) }
            GradientStop { position: 0.45; color: Qt.rgba(g.tint.r, g.tint.g, g.tint.b, g.strength * 0.45) }
            GradientStop { position: 1.0; color: Qt.rgba(g.tint.r, g.tint.g, g.tint.b, 0) }
        }
        PathRectangle { x: 0; y: 0; width: g.width; height: g.height }
    }
}

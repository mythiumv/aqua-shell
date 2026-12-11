pragma Singleton
import QtQuick
import Quickshell

// Apple (macOS Sequoia / iOS 18) dark materials + HyperOS-style motion, driven by settings
Singleton {
    id: root
    readonly property var o: Config.o
    readonly property bool classic: o.funClassicMac
    readonly property bool wild: o.funExaggerated

    // Type
    readonly property string font: o.font || "Adwaita Sans"
    readonly property string iconFont: "Material Symbols Rounded"

    // Rainbow accent (Fun)
    property real hue: 0
    NumberAnimation on hue {
        running: root.o.funRainbow
        from: 0; to: 1
        duration: 14000
        loops: Animation.Infinite
    }

    // Colors (Apple dark system palette)
    readonly property color accent: o.funRainbow ? Qt.hsla(hue, 0.85, 0.56, 1) : o.accent
    readonly property color text: "#f5f5f7"
    // Classic mode: no grey text (the 1-bit shader would dither it into noise)
    readonly property color textDim: classic ? "white" : Qt.rgba(0.96, 0.96, 0.97, 0.62)
    readonly property color textFaint: classic ? Qt.rgba(1, 1, 1, 0.8) : Qt.rgba(0.96, 0.96, 0.97, 0.38)
    readonly property color green: "#30d158"
    readonly property color red: "#ff453a"
    readonly property color orange: "#ff9f0a"
    readonly property color indigo: "#5e5ce6"

    // Materials. Glass alpha must stay above Hyprland's ignore_alpha (0.3) to get blur.
    // Classic mode needs opaque surfaces (the 1-bit shader treats <50% alpha as empty).
    readonly property color bar: classic ? "#101010" : Qt.rgba(0.10, 0.10, 0.11, Math.max(0.21, o.barOpacity))
    readonly property color glass: classic ? "#101010" : Qt.rgba(0.13, 0.13, 0.14, Math.max(0.31, o.glassOpacity))
    readonly property color glassBorder: classic ? "white" : Qt.rgba(1, 1, 1, 0.13)
    readonly property color module: classic ? "#181818" : Qt.rgba(1, 1, 1, 0.08)
    readonly property color moduleHover: Qt.rgba(1, 1, 1, 0.13)
    readonly property color hover: Qt.rgba(1, 1, 1, 0.11)
    readonly property color pressed: Qt.rgba(1, 1, 1, 0.18)

    // Geometry
    readonly property int barHeight: 32
    readonly property int radiusPanel: classic ? 3 : o.radius
    readonly property int radiusModule: classic ? 2 : Math.round(o.radius * 0.73)
    readonly property int gap: 10

    // Motion — matched to the Hyprland springs, scaled by the speed setting
    readonly property bool smooth: o.motionSmooth && !wild   // Extra smooth (Over-exaggerated wins)
    readonly property real speed: smooth ? 1.7 : o.motion === "relaxed" ? 1.35 : o.motion === "fast" ? 0.7 : 1.0
    readonly property real k: speed * (wild ? 1.7 : 1)
    readonly property int durSpring: Math.round(520 * k)
    readonly property int durSnap: Math.round(340 * k)
    readonly property int durExit: Math.round(200 * speed)
    readonly property int durFade: Math.round(160 * speed)
    readonly property real overshoot: wild ? 3.4 : smooth ? 0.5 : 1.25
    readonly property real popFrom: wild ? 0.35 : smooth ? 0.92 : 0.86
}

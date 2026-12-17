pragma Singleton
import QtQuick
import Quickshell
import "../services/motion.js" as M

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
    // output Boost visuals: orange, or the accent (Audio Lab → Output)
    readonly property color boost: o.boostAccent ? accent : orange
    readonly property color boostLight: o.boostAccent ? Qt.lighter(accent, 1.45) : "#ffd60a"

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

    // Motion — Animation style preset (services/motion.js) resolved into roles, scaled by the
    // Speed setting, Extra smooth and Over-exaggerated. Widgets bind to roles via RoleAnim/RoleColor.
    readonly property bool smooth: o.motionSmooth && !wild   // Extra smooth (Over-exaggerated wins)
    readonly property real speed: smooth ? 1.7 : o.motion === "relaxed" ? 1.35 : o.motion === "fast" ? 0.7 : 1.0
    readonly property real k: speed * (wild ? 1.7 : 1)
    readonly property string motionStyle: M.presetId(o.motionStyle)
    readonly property var m: M.resolve(motionStyle, { speed: speed, smooth: smooth, wild: wild })
    // a signature move's params for the current style, or null (switch off, or the style lacks it)
    function move(id) { return o.motionMoves && m.moves[id] ? m.moves[id] : null }
    function easing(name) {
        switch (name) {
        case "OutBack": return Easing.OutBack;
        case "InCubic": return Easing.InCubic;
        case "OutCubic": return Easing.OutCubic;
        case "InQuint": return Easing.InQuint;
        case "OutQuart": return Easing.OutQuart;
        default: return Easing.Linear;
        }
    }
    // older tokens, now read from the roles
    readonly property int durSpring: m.open.duration
    readonly property int durSnap: m.move.duration
    readonly property int durExit: m.close.duration
    readonly property int durFade: m.fade.duration
    readonly property real overshoot: m.open.overshoot
    readonly property real popFrom: m.open.popFrom
}

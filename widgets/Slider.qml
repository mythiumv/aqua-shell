import QtQuick
import qs.config

// macOS Control Center slider: white fill with a knob, icon inside the track.
// With `to` above 1 (output Boost) a tick marks 100%; past it the fill turns the boost color (Theme.boost), and with
// `live` on (the Mixer, while shown) a shimmer runs through the boosted part and the knob breathes.
Item {
    id: root
    property real value: 0
    property real to: 1
    property string icon
    property bool live: false
    signal moved(real v)

    implicitHeight: 26
    readonly property real span: width - height
    readonly property real fillWidth: height + Math.max(0, Math.min(1, value / to)) * span
    readonly property real unityX: height / 2 + Math.min(1, 1 / to) * span   // knob centre at 100%
    readonly property bool boosted: value > 1.001

    // 0 → 1 as the slider crosses 100%: drives every boost visual
    property real boostK: boosted ? 1 : 0
    Behavior on boostK { RoleAnim { role: root.boosted ? "resize" : "fadeOut" } }
    readonly property real bk: Math.max(0, Math.min(1, boostK))

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.14)
        clip: true

        Rectangle {
            height: parent.height
            width: root.fillWidth
            radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.92)
            Behavior on width { enabled: !ma.pressed; Snap { ms: 160; speedScaled: false } }
        }

        // the boosted part of the fill: from the 100% mark to the knob
        Item {
            x: root.unityX
            width: Math.max(0, root.fillWidth - root.unityX)
            height: parent.height
            clip: true
            opacity: root.bk
            visible: opacity > 0.01
            Behavior on width { enabled: !ma.pressed; Snap { ms: 160; speedScaled: false } }
            Rectangle {
                x: -root.unityX
                width: root.fillWidth
                height: parent.height
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.boostLight }
                    GradientStop { position: 1; color: Theme.boost }
                }
            }
            // shimmer: a soft light band sweeping towards the knob
            Rectangle {
                id: shine
                width: 34
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.55) }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
                }
                visible: root.live
                NumberAnimation on x {
                    running: root.live && root.boosted
                    loops: Animation.Infinite
                    from: -shine.width; to: Math.max(0, root.fillWidth - root.unityX - root.height / 2 - shine.width)   // ends under the knob, not past its rounded edge
                    duration: 1400
                    easing.type: Easing.InOutSine
                }
            }
        }

        // 100% tick, only when the range goes past it
        Rectangle {
            visible: root.to > 1.001
            x: root.unityX - 1
            width: 2
            height: parent.height * 0.42
            anchors.verticalCenter: parent.verticalCenter
            radius: 1
            color: root.value > 0.98 ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(1, 1, 1, 0.35)
            opacity: root.fillWidth - root.height / 2 > root.unityX + 6 || root.fillWidth < root.unityX - 4 ? 1 : 0
            Behavior on opacity { RoleAnim { role: "fade" } }
        }
    }

    // knob glow: breathes while boosted
    Rectangle {
        id: glow
        width: root.height
        height: root.height
        radius: width / 2
        x: knob.x
        color: Theme.boost
        opacity: 0
        visible: root.bk > 0.01
        SequentialAnimation {
            running: root.live && root.boosted
            loops: Animation.Infinite
            onStopped: { glow.scale = 1; glow.opacity = 0 }
            ParallelAnimation {
                NumberAnimation { target: glow; property: "scale"; from: 1; to: 1.55; duration: 1100; easing.type: Easing.OutCubic }
                NumberAnimation { target: glow; property: "opacity"; from: 0.55; to: 0; duration: 1100; easing.type: Easing.OutCubic }
            }
            PauseAnimation { duration: 300 }
        }
    }

    Rectangle {
        id: knob
        width: root.height
        height: root.height
        radius: width / 2
        x: root.fillWidth - width
        color: "white"
        border.width: 1 + root.bk
        border.color: Qt.rgba(Theme.boost.r * root.bk, Theme.boost.g * root.bk, Theme.boost.b * root.bk, 0.12 + 0.88 * root.bk)
        scale: 1 + 0.08 * root.bk * (root.live ? 1 : 0)
        Behavior on x { enabled: !ma.pressed; Snap { ms: 160; speedScaled: false } }
    }

    Icon {
        anchors.left: parent.left
        anchors.leftMargin: 5
        anchors.verticalCenter: parent.verticalCenter
        icon: root.icon
        size: 16
        fill: 1
        color: "#3a3a3c"
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        function upd(x) { root.moved(Math.max(0, Math.min(1, (x - root.height / 2) / root.span)) * root.to) }
        onPressed: m => upd(m.x)
        onPositionChanged: m => { if (pressed) upd(m.x) }
        onWheel: w => root.moved(Math.max(0, Math.min(root.to, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}

import QtQuick
import qs.config

// macOS Control Center slider: white fill with a knob, icon inside the track
Item {
    id: root
    property real value: 0
    property string icon
    signal moved(real v)

    implicitHeight: 26
    readonly property real fillWidth: height + Math.max(0, Math.min(1, value)) * (width - height)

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
    }

    Rectangle {
        // knob
        width: root.height
        height: root.height
        radius: width / 2
        x: root.fillWidth - width
        color: "white"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.12)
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
        function upd(x) { root.moved(Math.max(0, Math.min(1, (x - root.height / 2) / (root.width - root.height)))) }
        onPressed: m => upd(m.x)
        onPositionChanged: m => { if (pressed) upd(m.x) }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}

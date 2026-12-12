import QtQuick
import qs.config
import qs.widgets

// Round icon button (media controls, close buttons, CC toggles)
Rectangle {
    id: root
    property bool jiggles: true
    property string icon
    property int iconSize: 20
    property bool on: false
    property color onColor: Theme.accent
    property bool flat: false
    signal clicked()

    implicitWidth: 32
    implicitHeight: 32
    radius: width / 2
    color: on ? onColor : flat ? (ma.containsMouse ? Theme.hover : "transparent") : (ma.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.14))
    Behavior on color { RoleColor { ms: 160; speedScaled: false } }
    scale: ma.pressed ? 0.88 : 1
    Behavior on scale { Spring { role: "press"; ms: 300; speedScaled: false } }

    Icon {
        anchors.centerIn: parent
        icon: root.icon
        size: root.iconSize
        fill: root.on ? 1 : 0
    }

    Wiggle { active: root.jiggles }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}

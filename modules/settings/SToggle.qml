import QtQuick
import qs.config
import qs.widgets

// macOS switch
Rectangle {
    id: root
    property bool checked: false
    signal toggled(bool value)

    implicitWidth: 38
    implicitHeight: 22
    radius: height / 2
    color: checked ? Theme.accent : Qt.rgba(1, 1, 1, ma.containsMouse ? 0.22 : 0.16)
    Behavior on color { RoleColor { ms: 160; speedScaled: false } }

    Rectangle {
        width: 18
        height: 18
        radius: 9
        y: 2
        x: root.checked ? root.width - width - 2 : 2
        color: "white"
        Behavior on x { Spring { ms: 300; speedScaled: false } }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        onClicked: root.toggled(!root.checked)
    }
}

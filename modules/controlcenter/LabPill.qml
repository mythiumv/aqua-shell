import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

// A compact toggle in the Audio Lab CC tile: click toggles, scroll steps through options
Rectangle {
    id: root
    property string icon
    property string text
    property bool on: false
    property color onColor: Theme.accent
    signal clicked()
    signal stepped(int delta)

    Layout.fillWidth: true
    implicitHeight: 28
    radius: 14
    color: on ? onColor : ma.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.12)
    Behavior on color { RoleColor { role: "tint"; ms: 160; speedScaled: false } }
    scale: ma.pressed ? 0.94 : 1
    Behavior on scale { Spring { role: "press"; ms: 300; speedScaled: false } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 4
        Icon { icon: root.icon; size: 15; fill: root.on ? 1 : 0 }
        Label {
            text: root.text
            font.pixelSize: 11
            font.weight: root.on ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
        onWheel: w => root.stepped(w.angleDelta.y > 0 ? -1 : 1)
    }
}

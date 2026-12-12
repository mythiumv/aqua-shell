import QtQuick
import qs.config
import qs.widgets

// macOS push button
Rectangle {
    id: root
    property string text
    property bool primary: false
    property string icon
    signal clicked()

    implicitWidth: Math.max(28, row.implicitWidth + 20)
    implicitHeight: 24
    radius: 6
    color: primary ? (ma.containsMouse ? Qt.lighter(Theme.accent, 1.15) : Theme.accent) : (ma.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.12))
    scale: ma.pressed ? 0.95 : 1
    Behavior on scale { Spring { role: "press"; ms: 250; speedScaled: false } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        Icon { visible: root.icon !== ""; icon: root.icon; size: 15; anchors.verticalCenter: parent.verticalCenter }
        Label { visible: root.text !== ""; text: root.text; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}

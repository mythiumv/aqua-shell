import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

Module {
    id: root
    property string icon
    property string title
    property string status
    property bool on: false
    property color onColor: Theme.accent
    signal toggled()

    color: ma.containsMouse ? Theme.moduleHover : Theme.module
    Behavior on color { RoleColor { ms: 140; speedScaled: false } }
    scale: ma.pressed ? 0.96 : 1
    Behavior on scale { Spring { role: "press"; ms: 320; speedScaled: false } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 9
        CircleButton {
            icon: root.icon
            iconSize: 18
            on: root.on
            onColor: root.onColor
            onClicked: root.toggled()
        }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Label { text: root.title; font.pixelSize: 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
            Label { text: root.status; font.pixelSize: 12; color: Theme.textDim; Layout.fillWidth: true }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        z: -1
        onClicked: root.toggled()
    }
}

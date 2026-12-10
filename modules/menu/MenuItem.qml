import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

// macOS menu row: blue highlight on hover, optional shortcut hint
Rectangle {
    id: root
    property string text
    property string hint
    signal triggered()

    Layout.fillWidth: true
    implicitHeight: 26
    radius: 6
    color: ma.containsMouse ? Theme.accent : "transparent"

    Label {
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        font.pixelSize: 13
        font.weight: Font.Normal
    }
    Label {
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.hint
        font.pixelSize: 12
        font.weight: Font.Normal
        color: ma.containsMouse ? Qt.rgba(1, 1, 1, 0.8) : Theme.textFaint
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.triggered()
    }
}

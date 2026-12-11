import QtQuick
import qs.config
import qs.services
import qs.widgets

Rectangle {
    id: root
    property alias text: input.text
    property alias echoMode: input.echoMode
    property string placeholder
    property string icon
    signal accepted(string text)
    signal edited(string text)

    implicitWidth: 200
    implicitHeight: 26
    radius: 7
    color: Qt.rgba(1, 1, 1, 0.08)
    border.width: input.activeFocus ? 2 : 1
    border.color: input.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : Qt.rgba(1, 1, 1, 0.1)

    Icon {
        id: ic
        visible: root.icon !== ""
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.verticalCenter: parent.verticalCenter
        icon: root.icon
        size: 15
        color: Theme.textDim
    }
    TextInput {
        id: input
        anchors.left: ic.visible ? ic.right : parent.left
        anchors.right: parent.right
        anchors.leftMargin: ic.visible ? 5 : 9
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: 13
        selectionColor: Theme.accent
        clip: true
        onAccepted: root.accepted(text)
        onTextEdited: root.edited(text)
        Keys.onPressed: e => Sfx.type(e)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !input.text
            text: root.placeholder
            color: Theme.textFaint
            font: input.font
        }
    }
}

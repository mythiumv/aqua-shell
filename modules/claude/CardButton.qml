import QtQuick
import qs.config
import qs.widgets

// Button for Claude cards: clickable, and reachable with Tab, pressed with Enter/Space
Rectangle {
    id: root
    property string text
    property color tint: Theme.module   // Theme.accent for the main action, Theme.red for deny
    property bool selected: false
    signal clicked()

    activeFocusOnTab: true
    implicitWidth: label.implicitWidth + 24
    implicitHeight: 30
    radius: 15
    color: selected ? Theme.accent : ma.containsMouse ? Qt.lighter(tint, 1.25) : tint
    border.width: activeFocus ? 2 : 0
    border.color: "white"
    scale: ma.pressed ? 0.94 : 1
    Behavior on scale { Spring { role: "press"; ms: 260; speedScaled: false } }

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Label {
        id: label
        anchors.centerIn: parent
        text: root.text
        textFormat: Text.PlainText
        font.weight: Font.DemiBold
        color: "white"
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}

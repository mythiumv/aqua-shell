import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import qs.config
import qs.widgets

// Small picker: shows the current choice; click (or Enter) opens the options above it
Item {
    id: root
    property string icon
    property var options: []   // [{ value, label }]
    property string value
    signal picked(string value)
    function focusChip() { chip.forceActiveFocus() }

    implicitWidth: chip.implicitWidth
    implicitHeight: chip.implicitHeight
    z: open ? 10 : 0
    property bool open: false

    CardButton {
        id: chip
        text: (root.options.find(o => o.value === root.value)?.label ?? root.value) + "  ▾"
        onClicked: root.open = !root.open
        Keys.onEscapePressed: root.open = false
    }

    // lives on the window's top layer: inside the composer, the chat list under it ate the clicks
    Rectangle {
        id: pop
        parent: root.Window.contentItem ?? root
        z: 1000
        visible: root.open
        width: Math.max(140, menu.implicitWidth + 12)
        height: menu.implicitHeight + 12
        x: root.open ? root.mapToItem(parent, 0, 0).x : 0
        y: root.open ? root.mapToItem(parent, 0, 0).y - height - 6 : 0
        radius: 14
        color: Qt.rgba(0.11, 0.11, 0.12, 0.97)   // solid: the chat must not show through the menu
        border.width: 1
        border.color: Theme.glassBorder
        ColumnLayout {
            id: menu
            anchors.fill: parent
            anchors.margins: 6
            spacing: 2
            Repeater {
                model: root.options
                delegate: CardButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData.label
                    selected: modelData.value === root.value
                    tint: "transparent"
                    onClicked: { root.open = false; root.picked(modelData.value); }
                }
            }
        }
    }
}

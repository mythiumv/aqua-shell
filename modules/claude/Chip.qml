import QtQuick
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

    Rectangle {
        visible: root.open
        anchors.bottom: chip.top
        anchors.bottomMargin: 6
        width: Math.max(140, menu.implicitWidth + 12)
        height: menu.implicitHeight + 12
        radius: 12
        color: Theme.glass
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

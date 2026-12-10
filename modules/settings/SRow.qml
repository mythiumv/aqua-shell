import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

// One settings row: title (+ subtitle) on the left, controls on the right
Item {
    id: root
    property string title
    property string subtitle
    property string icon
    property color iconColor: Theme.accent
    default property alias control: slot.data
    readonly property bool first: parent && parent.children[0] === root

    Layout.fillWidth: true
    implicitHeight: Math.max(42, Math.max(labels.implicitHeight, slot.implicitHeight) + 16)

    Rectangle {
        visible: !root.first
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        height: 1
        color: Qt.rgba(1, 1, 1, 0.07)
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10

        Rectangle {
            visible: root.icon !== ""
            implicitWidth: 24
            implicitHeight: 24
            radius: 6
            color: root.iconColor
            Icon { anchors.centerIn: parent; icon: root.icon; size: 16; fill: 1; color: "white" }
        }
        ColumnLayout {
            id: labels
            Layout.fillWidth: true
            spacing: 1
            Label {
                Layout.fillWidth: true
                text: root.title
                font.pixelSize: 13
                font.weight: Font.Normal
            }
            Label {
                Layout.fillWidth: true
                visible: root.subtitle !== ""
                text: root.subtitle
                wrapMode: Text.Wrap
                font.pixelSize: 11
                font.weight: Font.Normal
                color: Theme.textDim
            }
        }
        RowLayout {
            id: slot
            spacing: 8
        }
    }
}

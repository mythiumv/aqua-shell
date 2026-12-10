import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

// Titled, rounded group of rows (System Settings style)
ColumnLayout {
    id: root
    property string title
    property string footer
    default property alias rows: col.data
    Layout.fillWidth: true
    spacing: 6

    Label {
        visible: root.title !== ""
        Layout.leftMargin: 4
        text: root.title
        font.pixelSize: 13
        font.weight: Font.Bold
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: col.implicitHeight
        radius: 10
        color: Qt.rgba(1, 1, 1, 0.05)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.07)
        ColumnLayout {
            id: col
            width: parent.width
            spacing: 0
        }
    }
    Label {
        visible: root.footer !== ""
        Layout.leftMargin: 4
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: root.footer
        font.pixelSize: 11
        font.weight: Font.Normal
        color: Theme.textFaint
    }
}

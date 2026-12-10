pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.widgets

// macOS segmented control; options: [{ label, value }]
Rectangle {
    id: root
    property var options: []
    property var current
    signal picked(var value)

    readonly property int idx: Math.max(0, options.findIndex(o => o.value === current))
    implicitWidth: row.implicitWidth + 4
    implicitHeight: 26
    radius: 7
    color: Qt.rgba(1, 1, 1, 0.08)

    Rectangle {
        // sliding selection
        y: 2
        height: parent.height - 4
        radius: 5
        color: Qt.rgba(1, 1, 1, 0.22)
        x: 2 + (row.children[root.idx]?.x ?? 0)
        width: row.children[root.idx]?.width ?? 0
        Behavior on x { Spring { duration: 380 } }
        Behavior on width { Spring { duration: 380 } }
    }
    Row {
        id: row
        x: 2
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: root.options
            Item {
                id: seg
                required property var modelData
                implicitWidth: Math.max(64, l.implicitWidth + 24)
                implicitHeight: 22
                Label {
                    id: l
                    anchors.centerIn: parent
                    text: seg.modelData.label
                    font.pixelSize: 12
                }
                MouseArea { anchors.fill: parent; onClicked: root.picked(seg.modelData.value) }
            }
        }
    }
}

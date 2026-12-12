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
        // via the Repeater: row.children isn't complete (or in order) when this first evaluates
        readonly property Item seg: rep.count > root.idx ? rep.itemAt(root.idx) : null
        x: 2 + (seg?.x ?? 0)
        width: seg?.width ?? 0
        Behavior on x { Spring { ms: 380; speedScaled: false } }
        Behavior on width { Spring { ms: 380; speedScaled: false } }
    }
    Row {
        id: row
        x: 2
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            id: rep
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

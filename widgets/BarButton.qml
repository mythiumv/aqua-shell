import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

Rectangle {
    id: root
    property bool jiggles: true
    default property alias content: row.data
    property bool active: false
    property int padding: 8
    signal clicked(var mouse)
    signal scrolled(var wheel)
    // where this button sits on its screen (the bar spans the screen from 0,0): signature moves grow from it
    function screenRect() { const p = mapToItem(null, 0, 0); return { x: p.x, y: p.y, w: width, h: height } }

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: Theme.barHeight - 8
    radius: 6
    color: active ? Theme.pressed : ma.containsMouse ? Theme.hover : "transparent"
    Behavior on color { RoleColor { ms: 120; speedScaled: false } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6
    }

    Wiggle { active: root.jiggles }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => root.clicked(m)
        onWheel: w => root.scrolled(w)
    }
}

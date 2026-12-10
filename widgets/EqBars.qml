import QtQuick

// Little "now playing" equaliser bars
Row {
    id: root
    property bool playing: true
    property color color: "white"
    property int barHeight: 14
    spacing: 2
    height: barHeight

    Repeater {
        model: 4
        Rectangle {
            id: bar
            required property int index
            width: 3
            radius: 1.5
            color: root.color
            anchors.bottom: parent.bottom
            height: root.barHeight * 0.3

            SequentialAnimation on height {
                running: root.playing && root.visible
                loops: Animation.Infinite
                NumberAnimation { to: root.barHeight * (0.55 + 0.45 * ((bar.index * 7) % 3) / 2); duration: 260 + bar.index * 70; easing.type: Easing.InOutSine }
                NumberAnimation { to: root.barHeight * 0.25; duration: 300 + bar.index * 50; easing.type: Easing.InOutSine }
                NumberAnimation { to: root.barHeight * (0.85 - bar.index * 0.1); duration: 240 + bar.index * 60; easing.type: Easing.InOutSine }
                NumberAnimation { to: root.barHeight * 0.4; duration: 280; easing.type: Easing.InOutSine }
            }
            Behavior on height { enabled: !root.playing; NumberAnimation { duration: 250 } }
            states: State { when: !root.playing; PropertyChanges { bar.height: 3 } }
        }
    }
}

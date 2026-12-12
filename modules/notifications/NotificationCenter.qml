pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Slides in from the right when the clock is clicked
AnimatedPanel {
    id: win
    anchors { top: true; right: true; bottom: true }
    margins { top: 6; right: 8; bottom: 8 }
    contentWidth: 372
    open: Ui.ncOpen && Ui.onScreen(screenName)
    origin: Item.TopRight
    slideX: 80
    onDismissed: Ui.ncOpen = false

    SystemClock { id: clock; precision: SystemClock.Minutes }

    MouseArea {
        anchors.fill: parent
        onClicked: Ui.ncOpen = false
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 6
        spacing: 10

        CalendarCard {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            date: clock.date
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.leftMargin: 12
            Layout.rightMargin: 4
            Label {
                Layout.fillWidth: true
                text: "Notifications"
                font.pixelSize: 15
                font.weight: Font.Bold
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.25)
            }
            Rectangle {
                visible: Notifs.history.length > 0
                implicitWidth: clear.implicitWidth + 20
                implicitHeight: 24
                radius: 12
                color: cm.containsMouse ? Qt.rgba(0.3, 0.3, 0.32, 0.75) : Qt.rgba(0.2, 0.2, 0.22, 0.65)
                Label { id: clear; anchors.centerIn: parent; text: "Clear All"; font.pixelSize: 12 }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: Notifs.clearAll() }
            }
        }

        Glass {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            implicitHeight: 64
            visible: Notifs.history.length === 0
            radius: 18
            Label {
                anchors.centerIn: parent
                text: "No Notifications"
                color: Theme.textDim
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8
            clip: true
            topMargin: 8
            leftMargin: 8
            model: ScriptModel { values: [...Notifs.history].reverse() }
            delegate: NotifCard {
                required property var modelData
                notif: modelData
                width: ListView.view.width - 8
                now: clock.date.getTime()
            }
            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
                NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: Theme.durSpring; easing.type: Easing.OutBack }
            }
            remove: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "x"; to: 380; duration: 240; easing.type: Easing.InCubic }
                    NumberAnimation { property: "opacity"; to: 0; duration: 240 }
                }
            }
            displaced: Transition {
                NumberAnimation { properties: "x,y"; duration: Theme.durSnap; easing.type: Easing.OutBack; easing.overshoot: 1.0 }
                NumberAnimation { property: "opacity"; to: 1; duration: 150 }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.config
import qs.widgets
import qs.services

// Banners in the top-right corner
PanelWindow {
    id: win
    anchors { top: true; right: true }
    margins { top: 2; right: 0 }
    implicitWidth: 384
    implicitHeight: 640
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.namespace: "aqua-panel"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region { item: list.contentItem }

    // Only mapped while banners are on screen: an idle mapped window costs ~70 MB on NVIDIA.
    // `linger` keeps it up for the slide-out of the last banner.
    readonly property bool hasBanners: Notifs.popups.some(n => !!n)
    visible: hasBanners || linger.running
    onHasBannersChanged: if (!hasBanners) linger.restart()
    Timer { id: linger; interval: 400 }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Item {
        anchors.fill: parent
        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            interactive: false
            opacity: Ui.ncOpen ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 150 } }

            model: ScriptModel { values: Notifs.popups.filter(n => !!n) }

            delegate: FxItem {
                id: cell
                required property var modelData
                width: 360
                height: card.height
                Velocity { id: vx; value: cell.x }
                motion: Qt.vector2d(vx.velocity, 0)

                NotifCard {
                    id: card
                    notif: cell.modelData
                    width: 360
                    now: clock.date.getTime()

                    Timer {
                        running: !card.hovered && card.notif?.urgency !== NotificationUrgency.Critical
                        interval: Config.o.bannerSeconds * 1000
                        onTriggered: Notifs.removePopup(card.notif)
                    }
                }
            }

            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "x"; from: 380; to: 0; duration: Theme.durSpring; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
                }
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

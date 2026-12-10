import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// macOS-style menu bar. The Dynamic Island floats over its centre.
PanelWindow {
    id: root
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    color: "transparent"
    WlrLayershell.namespace: "aqua-bar"
    WlrLayershell.layer: WlrLayer.Top

    readonly property var o: Config.o
    readonly property var app: ToplevelManager.activeToplevel
    readonly property string appName: {
        if (!app) return "Desktop";
        if (app.appId === "org.quickshell") return app.title || "Aqua";
        const e = DesktopEntries.heuristicLookup(app.appId);
        return e?.name || app.appId || "Desktop";
    }
    readonly property string timeFormat: (o.clock24h ? "HH:mm" : "h:mm") + (o.clockSeconds ? ":ss" : "") + (o.clock24h ? "" : " AP")

    SystemClock {
        id: clock
        precision: root.o.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    FxItem {
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            color: Theme.bar
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.classic ? "white" : Qt.rgba(1, 1, 1, 0.06)
            }
        }

        // ── left ──
        RowLayout {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            BarButton {
                padding: 9
                active: Ui.menuOpen
                Icon { visible: !Theme.classic; icon: "blur_on"; size: 18; fill: 1 }
                HappyComputer { visible: Theme.classic; size: 16 }
                onClicked: Ui.toggleMenu()
            }
            BarButton {
                visible: root.o.barAppName
                Label {
                    text: root.appName
                    font.weight: Font.Bold
                    Layout.maximumWidth: 260
                }
            }
            Item { implicitWidth: 6 }
            Workspaces { visible: root.o.barWorkspaces }
        }

        // ── right ──
        RowLayout {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Telemetry {}
            Tray { bar: root }

            BarButton {
                Icon { icon: Net.icon; size: 17 }
                onClicked: Ui.toggleCC()
            }
            BarButton {
                Icon { icon: Audio.icon; size: 18; fill: 1 }
                onClicked: m => m.button === Qt.MiddleButton ? Audio.toggleMute() : Ui.toggleCC()
                onScrolled: w => Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05))
            }
            BarButton {
                Icon { icon: "smart_toy"; size: 18 }
                onClicked: Quickshell.execDetached({ command: [Config.terminal, "claude"], workingDirectory: Quickshell.env("HOME") })
            }
            BarButton {
                active: Ui.ccOpen
                Icon { icon: "toggle_on"; size: 20 }
                onClicked: Ui.toggleCC()
            }
            BarButton {
                active: Ui.ncOpen
                Icon {
                    visible: Config.o.dnd
                    icon: "dark_mode"
                    size: 15
                    fill: 1
                }
                Label {
                    visible: root.o.clockDate
                    text: Qt.formatDateTime(clock.date, "ddd d MMM")
                }
                Label {
                    text: Qt.formatDateTime(clock.date, root.timeFormat)
                    font.features: ({ "tnum": 1 })
                }
                onClicked: Ui.toggleNC()
            }
        }
    }
}

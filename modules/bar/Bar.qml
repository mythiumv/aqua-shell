import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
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

    // Dynamic Island cut-out: a rounded gap in the glass around the island (the island is centred on the screen)
    property var island: null
    readonly property Item pill: island?.pillItem ?? null
    readonly property bool cutout: root.o.islandCutout && root.o.islandEnabled && pill !== null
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
            color: root.cutout ? "transparent" : Theme.bar
            // with the cut-out: the same glass, drawn as the bar minus a rounded gap around the island
            Shape {
                anchors.fill: parent
                visible: root.cutout
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    id: cut
                    readonly property int gap: 5
                    readonly property real hw: (root.pill?.width ?? 0) + gap * 2
                    readonly property real hh: (root.pill?.height ?? 0) + gap * 2
                    fillColor: Theme.bar
                    strokeWidth: -1
                    fillRule: ShapePath.OddEvenFill
                    PathRectangle { width: root.width; height: root.height }
                    PathRectangle {
                        x: (root.width - cut.hw) / 2
                        y: (root.pill?.y ?? 0) - cut.gap
                        width: cut.hw
                        height: cut.hh
                        radius: Math.min(cut.hh / 2, (root.pill?.radius ?? 0) + cut.gap)
                    }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                visible: !root.cutout   // would run through the gap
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
                active: Ui.menuOpen && Ui.onScreen(root.screen?.name)
                Icon { visible: !Theme.classic; icon: "blur_on"; size: 18; fill: 1 }
                HappyComputer { visible: Theme.classic; size: 16 }
                onClicked: Ui.toggleMenu()
            }
            BarButton {
                id: appBtn
                visible: root.o.barAppName
                active: Ui.windowMenuOpen && Ui.onScreen(root.screen?.name)
                onClicked: if (root.app) Ui.toggleWindowMenu(appBtn.mapToItem(null, 0, 0).x)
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
            Tray { bar: root; visible: root.o.barTray }

            BarButton {
                visible: root.o.barNetwork
                Icon { icon: Net.icon; size: 17 }
                onClicked: Ui.toggleCC(screenRect(), root.screen?.name ?? "")
            }
            BarButton {
                visible: root.o.barSound
                Icon { icon: Audio.icon; size: 18; fill: 1 }
                onClicked: m => m.button === Qt.MiddleButton ? Audio.toggleMute() : m.button === Qt.RightButton ? Ui.toggleMixer() : Ui.toggleCC(screenRect(), root.screen?.name ?? "")
                onScrolled: w => Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05))
            }
            // recording: red dot, click stops and saves
            BarButton {
                visible: Recorder.recording && root.o.barRecording
                Rectangle {
                    width: 10; height: 10; radius: 5
                    color: Theme.red
                    SequentialAnimation on opacity {
                        running: Recorder.recording
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                    }
                }
                onClicked: Recorder.stop()
            }
            BarButton {
                visible: root.o.barTide
                active: Ui.claudeOpen
                // spins while Claude works, pulses when it needs you or finished while collapsed
                Image {
                    id: claudeLogo
                    source: "../../assets/claude.svg"
                    sourceSize: Qt.size(16, 16)
                    NumberAnimation on rotation {
                        running: Claude.state.busy && !Claude.attention
                        from: 0; to: 360; duration: 2400; loops: Animation.Infinite
                        onRunningChanged: if (!running) claudeLogo.rotation = 0
                    }
                    SequentialAnimation on scale {
                        running: Claude.attention
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) claudeLogo.scale = 1
                        NumberAnimation { to: 1.3; duration: 420; easing.type: Easing.OutCubic }
                        NumberAnimation { to: 1; duration: 520; easing.type: Easing.InOutCubic }
                    }
                }
                onClicked: Ui.toggleClaude()
            }
            BarButton {
                visible: root.o.barControlCenter
                active: Ui.ccOpen && Ui.onScreen(root.screen?.name)
                Icon { icon: "toggle_on"; size: 20 }
                onClicked: Ui.toggleCC(screenRect(), root.screen?.name ?? "")
                // remembered so keyboard / IPC opens still grow from here
                function remember() {
                    const r = Object.assign({}, Ui.ccButtonRect);
                    r[root.screen?.name ?? ""] = visible ? screenRect() : null;
                    Ui.ccButtonRect = r;
                }
                onXChanged: remember()
                onVisibleChanged: remember()
                Component.onCompleted: remember()
            }
            BarButton {
                active: Ui.ncOpen && Ui.onScreen(root.screen?.name)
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

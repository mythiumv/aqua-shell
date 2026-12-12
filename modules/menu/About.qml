pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

// macOS "About This Mac"-style window
PanelWindow {
    id: win
    anchors.top: true
    margins.top: Math.round((screen?.height ?? 1080) * 0.22)
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 340
    implicitHeight: card.height + 20
    color: "transparent"
    visible: false
    WlrLayershell.namespace: "aqua-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    readonly property bool open: Ui.aboutOpen && Ui.onScreen(screenName)
    // the screen this copy lives on, read once: re-reading `screen` in `open` loops when the window maps
    property string screenName: ""
    Component.onCompleted: screenName = screen?.name ?? ""
    property var info: ({})
    onOpenChanged: if (open) { visible = true; proc.running = true }

    HyprlandFocusGrab {
        active: win.open && win.visible
        windows: [win]
        onCleared: Ui.aboutOpen = false
    }

    Process {
        id: proc
        command: ["sh", "-c", `
            . /etc/os-release
            echo "os=$NAME"
            echo "kernel=$(uname -r)"
            echo "cpu=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed 's/^ *//; s/ [0-9]*-Core Processor//')"
            echo "gpu=$(lspci 2>/dev/null | grep -iE 'vga|3d' | head -1 | sed 's/.*: //; s/.*\\[\\(.*\\)\\].*/\\1/')"
            echo "mem=$(awk '/MemTotal/ {printf "%.0f GB", $2/1024/1024}' /proc/meminfo)"
            echo "wm=Hyprland $(hyprctl version -j 2>/dev/null | grep -m1 '"tag"' | cut -d'"' -f4)"
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                const o = {};
                for (const l of text.trim().split("\n")) {
                    const i = l.indexOf("=");
                    if (i > 0) o[l.slice(0, i)] = l.slice(i + 1);
                }
                win.info = o;
            }
        }
    }

    FxItem {
        anchors.fill: parent
        Velocity { id: vScale; value: card.scale }
        zoomRate: Qt.vector2d(vScale.velocity / Math.max(0.2, card.scale), vScale.velocity / Math.max(0.2, card.scale))
        zoomCenter: Qt.point((card.x + card.width / 2) / Math.max(1, width), (card.y + card.height / 2) / Math.max(1, height))
        Glass {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            width: 320
            height: col.implicitHeight + 40
            radius: 20
            color: Qt.rgba(0.14, 0.14, 0.15, 0.7)
            scale: win.open ? 1 : 0.88
            opacity: win.open ? 1 : 0
            Behavior on scale { NumberAnimation { duration: win.open ? Theme.durSpring : Theme.durExit; easing.type: win.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: Theme.overshoot } }
            Behavior on opacity { NumberAnimation { duration: win.open ? 160 : Theme.durExit } }
            onOpacityChanged: if (opacity === 0 && !win.open) win.visible = false

            CircleButton {
                x: 12; y: 12
                implicitWidth: 14; implicitHeight: 14
                icon: ""
                color: "#ff5f57"
                onClicked: Ui.aboutOpen = false
            }

            ColumnLayout {
                id: col
                anchors.fill: parent
                anchors.margins: 20
                anchors.topMargin: 30
                spacing: 6

                ClippingRectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 92
                    implicitHeight: 92
                    radius: 24
                    AquaMini { anchors.fill: parent }
                    Icon { anchors.centerIn: parent; icon: "blur_on"; size: 52; fill: 1; color: "white" }
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 10
                    text: win.info.os ?? "Linux"
                    font.pixelSize: 24
                    font.weight: Font.Bold
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Kernel " + (win.info.kernel ?? "")
                    color: Theme.textDim
                    font.pixelSize: 12
                    font.weight: Font.Normal
                }
                GridLayout {
                    Layout.topMargin: 16
                    Layout.alignment: Qt.AlignHCenter
                    columns: 2
                    columnSpacing: 10
                    rowSpacing: 5
                    Repeater {
                        model: [["Chip", win.info.cpu], ["Graphics", win.info.gpu], ["Memory", win.info.mem], ["Shell", "Aqua · " + (win.info.wm ?? "Hyprland")]].reduce((a, b) => a.concat(b), [])
                        delegate: Label {
                            required property var modelData
                            required property int index
                            Layout.alignment: index % 2 ? Qt.AlignLeft : Qt.AlignRight
                            Layout.maximumWidth: index % 2 ? 190 : 80
                            text: modelData ?? "…"
                            font.pixelSize: 12
                            font.weight: index % 2 ? Font.Normal : Font.DemiBold
                            color: index % 2 ? Theme.textDim : Theme.text
                        }
                    }
                }
            }
        }
    }
}

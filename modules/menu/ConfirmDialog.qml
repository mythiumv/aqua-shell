import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// macOS "Are you sure you want to shut down…?" sheet with a 60 s countdown
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: false
    WlrLayershell.namespace: "aqua-dialog"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property bool open: Ui.confirm !== "" && Ui.onScreen(screenName)
    // the screen this copy lives on, read once: re-reading `screen` in `open` loops when the window maps
    property string screenName: ""
    Component.onCompleted: screenName = screen?.name ?? ""
    property string action: ""
    property int left: 60

    readonly property var texts: ({
        restart:  { q: "Are you sure you want to restart your computer now?", verb: "restart", btn: "Restart" },
        shutdown: { q: "Are you sure you want to shut down your computer now?", verb: "shut down", btn: "Shut Down" },
        logout:   { q: "Are you sure you want to quit all applications and log out now?", verb: "log you out", btn: "Log Out" }
    })
    readonly property var t: texts[action] ?? texts.shutdown

    onOpenChanged: {
        if (open) {
            action = Ui.confirm;
            left = 60;
            visible = true;
            keys.forceActiveFocus();
        }
    }

    function cancel() { Ui.confirm = "" }
    function confirm() { const a = action; Ui.confirm = ""; Power.run(a) }

    Timer {
        running: win.open
        interval: 1000
        repeat: true
        onTriggered: if (--win.left <= 0) win.confirm()
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: win.open ? 0.35 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        onOpacityChanged: if (opacity === 0 && !win.open) win.visible = false
        MouseArea { anchors.fill: parent; onClicked: win.cancel() }
    }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: win.cancel()
        Keys.onReturnPressed: win.confirm()
    }

    FxItem {
        anchors.fill: parent
        Velocity { id: vScale; value: card.scale }
        zoomRate: Qt.vector2d(vScale.velocity / Math.max(0.2, card.scale), vScale.velocity / Math.max(0.2, card.scale))
        zoomCenter: Qt.point((card.x + card.width / 2) / Math.max(1, width), (card.y + card.height / 2) / Math.max(1, height))
        Glass {
            id: card
            anchors.centerIn: parent
            width: 300
            height: col.implicitHeight + 36
            radius: 16
            color: Qt.rgba(0.16, 0.16, 0.17, 0.72)
            scale: win.open ? 1 : 0.85
            opacity: win.open ? 1 : 0
            Behavior on scale { NumberAnimation { duration: win.open ? Theme.durSpring : Theme.durExit; easing.type: win.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: Theme.overshoot } }
            Behavior on opacity { NumberAnimation { duration: 160 } }

            ColumnLayout {
                id: col
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 56
                    implicitHeight: 56
                    radius: 14
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#3a3a3c" }
                        GradientStop { position: 1; color: "#1c1c1e" }
                    }
                    Icon { anchors.centerIn: parent; icon: win.action === "logout" ? "logout" : win.action === "restart" ? "restart_alt" : "power_settings_new"; size: 30 }
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: win.t.q
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: "If you do nothing, the computer will " + win.t.verb + " automatically in " + win.left + " seconds."
                    font.pixelSize: 12
                    font.weight: Font.Normal
                    color: Theme.textDim
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    spacing: 8
                    Repeater {
                        model: [{ label: "Cancel", primary: false }, { label: win.t.btn, primary: true }]
                        Rectangle {
                            id: b
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: 8
                            color: modelData.primary ? (bm.containsMouse ? "#3395ff" : Theme.accent) : (bm.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.13))
                            Label { anchors.centerIn: parent; text: b.modelData.label; font.pixelSize: 13 }
                            MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; onClicked: b.modelData.primary ? win.confirm() : win.cancel() }
                        }
                    }
                }
            }
        }
    }
}

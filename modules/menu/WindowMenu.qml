pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.widgets

// The focused window's menu: opened from the app name in the bar. Acts on the window that was
// focused when it opened (by address), even if focus moves meanwhile.
AnimatedPanel {
    id: win
    anchors { top: true; left: true }
    margins { top: 3; left: Math.max(6, Ui.windowMenuX) }
    contentWidth: 250
    contentHeight: card.height
    open: Ui.windowMenuOpen && w !== null && Ui.onScreen(screenName)
    origin: Item.TopLeft
    onDismissed: Ui.windowMenuOpen = false

    property var w: null   // hyprctl activewindow, read when the menu opens
    Connections {
        target: Ui
        function onWindowMenuOpenChanged() { if (Ui.windowMenuOpen) { win.w = null; query.running = true } }
    }
    Process {
        id: query
        command: ["hyprctl", "-j", "activewindow"]
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null;
                try { j = JSON.parse(text); } catch (e) {}
                if (j && j.address) win.w = j; else Ui.windowMenuOpen = false;   // nothing focused
            }
        }
    }

    readonly property string addr: w?.address ?? ""
    readonly property var desktops: Hyprland.workspaces.values.filter(x => x.id > 0 && x.id !== w?.workspace?.id).sort((a, b) => a.id - b.id)
    function act(lua) {
        Quickshell.execDetached(["hyprctl", "dispatch", lua]);
        Ui.windowMenuOpen = false;
    }

    Glass {
        id: card
        width: parent.width
        height: col.implicitHeight + 12
        radius: 12

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 6
            spacing: 0

            MenuItem {
                text: win.w?.floating ? "Tile Window" : "Float Window"
                hint: "Super Z"
                onTriggered: win.act(`hl.dsp.window.float({ action = "toggle", window = "address:${win.addr}" })`)
            }
            MenuItem {
                text: "Minimize"
                hint: "Super D"
                onTriggered: win.act(`hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "address:${win.addr}" })`)
            }
            MenuItem {
                text: (win.w?.fullscreen ?? 0) > 0 ? "Exit Full Screen" : "Enter Full Screen"
                onTriggered: win.act(`hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle", window = "address:${win.addr}" })`)
            }
            MenuItem {
                visible: win.w?.floating ?? false
                text: win.w?.pinned ? "Unpin from All Desktops" : "Pin on All Desktops"
                onTriggered: win.act(`hl.dsp.window.pin({ action = "toggle", window = "address:${win.addr}" })`)
            }
            MenuSeparator {}
            Repeater {
                model: win.desktops
                MenuItem {
                    required property var modelData
                    text: "Move to Desktop " + modelData.id
                    onTriggered: win.act(`hl.dsp.window.move({ workspace = ${modelData.id}, follow = false, window = "address:${win.addr}" })`)
                }
            }
            MenuItem {
                text: "Move to New Desktop"
                onTriggered: win.act(`hl.dsp.window.move({ workspace = "emptynm", follow = false, window = "address:${win.addr}" })`)
            }
            MenuSeparator {}
            MenuItem {
                text: "Close Window"
                hint: "Super Q"
                onTriggered: win.act(`hl.dsp.window.close({ window = "address:${win.addr}" })`)
            }
        }
    }
}

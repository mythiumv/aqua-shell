pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.widgets
import qs.modules.wallpaper
import "../../services/mission.js" as M

// Mission Control (Super+Tab): the focused monitor's windows spread out, desktops along the top.
// Click a window to go to it, a desktop to switch to it, drag a window onto a desktop to move it.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: false
    WlrLayershell.namespace: "aqua-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property bool open: Ui.missionOpen && Ui.missionMonitor === screen?.name   // monitor fixed when opened
    property bool spread: false            // windows in the grid (true) or at their real place (false)
    property var clients: []               // hyprctl clients on this monitor's active workspace
    property var allClients: []            // every client, for the desktop thumbnails
    property var mon: ({ x: 0, y: 0, width: 1920, height: 1080, scale: 1 })
    property int wsId: Hyprland.focusedWorkspace?.id ?? 1

    onOpenChanged: {
        if (open) { closing.stop(); query.running = true; }
        else if (visible) { spread = false; closing.restart(); }
    }
    Timer { id: closing; interval: Theme.durSnap; onTriggered: win.visible = false }

    function dispatch(lua) { Quickshell.execDetached(["hyprctl", "dispatch", lua]) }
    function close() { Ui.missionOpen = false }
    function refresh() { requery.restart() }
    Timer { id: requery; interval: 120; onTriggered: query.running = true }

    Process {
        id: query
        command: ["sh", "-c", 'printf "[%s,%s]" "$(hyprctl -j clients)" "$(hyprctl -j monitors)"']
        stdout: StdioCollector {
            onStreamFinished: {
                let j;
                try { j = JSON.parse(text); } catch (e) { return; }
                const m = j[1].find(x => x.name === win.screen?.name);
                if (!m) return;
                win.mon = m;
                win.wsId = m.activeWorkspace.id;
                const mapped = j[0].filter(c => c.mapped && !c.hidden && c.monitor === m.id && c.workspace.id > 0);
                win.allClients = mapped;
                win.clients = mapped.filter(c => c.workspace.id === m.activeWorkspace.id)
                    .sort((a, b) => a.focusHistoryID - b.focusHistoryID).reverse();
                // also when reopened mid-close (still visible, spread already false)
                if (win.open && !win.spread) { win.visible = true; spreadLater.restart(); }
            }
        }
    }
    Timer { id: spreadLater; interval: 16; onTriggered: win.spread = true }

    Connections {
        target: Hyprland
        enabled: win.visible
        function onRawEvent(e) {
            if (["openwindow", "closewindow", "movewindowv2", "workspacev2", "changefloatingmode", "fullscreen"].includes(e.name)) win.refresh();
        }
    }

    // logical-pixel helpers (hyprctl reports layout coordinates)
    readonly property real sw: width
    readonly property real sh: height
    readonly property int stripH: 150
    readonly property var gridRects: M.grid(clients.map(c => ({ w: c.size[0], h: c.size[1] })), sw - 160, sh - stripH - 90, 36)

    // ── backdrop: dims and (Hyprland blur) frosts the desktop; click empty space to close ──
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.42)
        opacity: win.spread ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFade } }
        MouseArea { anchors.fill: parent; onClicked: win.close() }
    }

    Item {
        anchors.fill: parent
        focus: win.visible
        Keys.onEscapePressed: win.close()
    }

    // ── desktops ──
    Row {
        id: strip
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.spread ? 22 : -win.stripH
        Behavior on y { NumberAnimation { duration: Theme.durSnap; easing.type: Easing.OutCubic } }
        spacing: 18

        Repeater {
            model: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === win.screen?.name).sort((a, b) => a.id - b.id)

            Item {
                id: desk
                required property var modelData
                readonly property int wid: modelData.id
                readonly property bool current: wid === win.wsId
                readonly property bool target: dropProbe.over === wid
                width: 176; height: 99 + 22
                property var dropZone: thumb

                Rectangle {
                    id: thumb
                    width: 176; height: 99
                    radius: 10
                    color: "#222"
                    clip: true
                    border.width: desk.current || desk.target ? 3 : 1
                    border.color: desk.target ? Theme.accent : desk.current ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.15)
                    scale: desk.target ? 1.06 : deskMa.containsMouse ? 1.03 : 1
                    Behavior on scale { NumberAnimation { duration: 140 } }
                    WallpaperImage { anchors.fill: parent; anchors.margins: 1 }
                    // the desktop's windows as small cards with their app icon
                    Repeater {
                        model: win.allClients.filter(c => c.workspace.id === desk.wid)
                        Rectangle {
                            required property var modelData
                            readonly property real k: thumb.width / win.mon.width * win.mon.scale
                            x: (modelData.at[0] - win.mon.x) * k
                            y: (modelData.at[1] - win.mon.y) * k
                            width: Math.max(8, modelData.size[0] * k)
                            height: Math.max(6, modelData.size[1] * k)
                            radius: 3
                            color: Qt.rgba(0.17, 0.17, 0.19, 0.9)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.12)
                            Image {
                                anchors.centerIn: parent
                                width: Math.min(18, parent.height - 4); height: width
                                source: Quickshell.iconPath(DesktopEntries.heuristicLookup(parent.modelData.class)?.icon ?? parent.modelData.class, "application-x-executable")
                                sourceSize: Qt.size(36, 36)
                            }
                        }
                    }
                    MouseArea {
                        id: deskMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { win.dispatch(`hl.dsp.focus({ workspace = ${desk.wid} })`); win.refresh(); }
                    }
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    text: "Desktop " + desk.wid
                    font.pixelSize: 12
                    color: desk.current ? Theme.text : Theme.textDim
                }
            }
        }
        // new desktop
        Rectangle {
            width: 56; height: 99
            radius: 10
            color: plusMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.15)
            Icon { anchors.centerIn: parent; icon: "add"; size: 26 }
            MouseArea {
                id: plusMa
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { win.dispatch('hl.dsp.focus({ workspace = "emptynm" })'); win.refresh(); }
            }
        }
    }

    // which desktop the dragged window is over (desktop id, or 0)
    QtObject {
        id: dropProbe
        property int over: 0
        function update(item, px, py) {
            over = 0;
            for (let i = 0; i < strip.children.length; i++) {
                const d = strip.children[i];
                if (!d.dropZone) continue;
                const p = item.mapToItem(d.dropZone, px, py);
                if (p.x >= 0 && p.y >= 0 && p.x <= d.dropZone.width && p.y <= d.dropZone.height) { over = d.wid; return; }
            }
        }
    }

    // ── windows ──
    Repeater {
        model: ScriptModel { values: win.clients; objectProp: "address" }

        Item {
            id: tile
            required property var modelData
            required property int index
            readonly property var hl: Hyprland.toplevels.values.find(t => "0x" + t.address === modelData.address || t.address === modelData.address) ?? null
            readonly property var g: win.gridRects[index] ?? { x: 0, y: 0, w: 100, h: 60 }
            readonly property real k: win.mon.scale
            // real place (logical px on this monitor) ↔ grid place
            x: win.spread ? 80 + g.x : modelData.at[0] - win.mon.x
            y: win.spread ? win.stripH + 50 + g.y : modelData.at[1] - win.mon.y
            width: win.spread ? g.w : modelData.size[0]
            height: win.spread ? g.h : modelData.size[1]
            Behavior on x { NumberAnimation { duration: Theme.durSnap; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: Theme.durSnap; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: Theme.durSnap; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: Theme.durSnap; easing.type: Easing.OutCubic } }
            z: ma.drag.active ? 10 : 1

            Item {
                id: body
                width: tile.width
                height: tile.height
                Behavior on x { enabled: !ma.drag.active; NumberAnimation { duration: Theme.durSnap; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: !ma.drag.active; NumberAnimation { duration: Theme.durSnap; easing.type: Easing.OutCubic } }
                scale: ma.drag.active ? (dropProbe.over ? 0.35 : 0.8) : hov.hovered && win.spread ? 1.02 : 1
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                HoverHandler { id: hov }
                readonly property bool hot: hov.hovered && win.spread && !ma.drag.active

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    radius: 13
                    color: "transparent"
                    border.width: 3
                    border.color: Theme.accent
                    opacity: body.hot ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: "#1c1c1e"
                    clip: true
                    ScreencopyView {
                        anchors.fill: parent
                        captureSource: tile.hl?.wayland ?? null
                        live: win.visible
                    }
                }
                // app icon + title under the window
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    anchors.topMargin: 8
                    spacing: 6
                    opacity: win.spread && !ma.drag.active ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.durFade } }
                    Image {
                        width: 20; height: 20
                        anchors.verticalCenter: parent.verticalCenter
                        source: Quickshell.iconPath(DesktopEntries.heuristicLookup(tile.modelData.class)?.icon ?? tile.modelData.class, "application-x-executable")
                        sourceSize: Qt.size(40, 40)
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tile.modelData.title || tile.modelData.class
                        font.pixelSize: 12
                        width: Math.min(implicitWidth, Math.max(80, tile.width - 30))
                        elide: Text.ElideRight
                    }
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: win.spread
                    drag.target: body
                    drag.threshold: 8
                    onPositionChanged: m => { if (drag.active) dropProbe.update(body, m.x, m.y) }
                    onReleased: {
                        const target = dropProbe.over;
                        dropProbe.over = 0;
                        const moved = drag.active || Math.abs(body.x) > 8 || Math.abs(body.y) > 8;
                        Qt.callLater(() => { body.x = 0; body.y = 0; });   // after drag.active clears, so it animates back
                        if (target && target !== tile.modelData.workspace.id) {
                            win.dispatch(`hl.dsp.window.move({ workspace = ${target}, follow = false, window = "address:${tile.modelData.address}" })`);
                            win.refresh();
                        } else if (!moved) {
                            win.dispatch(`hl.dsp.focus({ window = "address:${tile.modelData.address}" })`);
                            win.close();
                        }
                    }
                }
                // close button
                CircleButton {
                    x: -9; y: -9
                    implicitWidth: 24; implicitHeight: 24
                    iconSize: 15
                    icon: "close"
                    jiggles: false
                    visible: body.hot
                    color: Qt.rgba(0.3, 0.3, 0.32, 0.95)
                    onClicked: { win.dispatch(`hl.dsp.window.close({ window = "address:${tile.modelData.address}" })`); win.refresh(); }
                }
            }
        }
    }

    Label {
        anchors.centerIn: parent
        visible: win.spread && win.clients.length === 0
        text: "No windows on this desktop"
        color: Theme.textDim
        font.pixelSize: 15
    }
}

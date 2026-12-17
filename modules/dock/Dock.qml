pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.widgets

// macOS dock: magnifies under the cursor, bounces launching apps, hides when windows are open.
// Shows on an empty workspace, or when the cursor touches the bottom edge. Never over fullscreen.
PanelWindow {
    id: win
    anchors.bottom: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Math.max(600, staticWidth + 200)
    implicitHeight: maxSize + 90
    color: "transparent"
    WlrLayershell.namespace: "aqua-dock"
    WlrLayershell.layer: WlrLayer.Top
    // input region: a static item (never transformed), so it stays correct while the dock slides
    // (one item that resizes: Region tracks geometry, but not swapping items)
    mask: Region { item: hitArea }

    readonly property var o: Config.o
    readonly property int base: o.dockSize
    readonly property int maxSize: Math.round(o.dockSize * o.dockMagnify)
    readonly property int spacing: 6
    readonly property int pad: 8
    readonly property real range: 150

    // ── visibility ──
    readonly property var ws: Hyprland.focusedWorkspace
    readonly property bool fullscreen: ws?.hasFullscreen ?? false
    readonly property bool empty: (ws?.toplevels?.values?.length ?? 0) === 0
    property bool revealed: false
    readonly property bool shown: o.dockEnabled && !fullscreen && (empty || revealed || !o.dockAutohide || o.funJiggle)

    Timer { id: hideTimer; interval: 450; onTriggered: win.revealed = false }

    // ── items: pinned apps, separator, other running apps ──
    readonly property var toplevels: ToplevelManager.toplevels.values
    function idFor(t) {
        const e = DesktopEntries.heuristicLookup(t.appId);
        return e ? e.id : t.appId;
    }
    function windowsFor(id) { return toplevels.filter(t => idFor(t) === id) }

    readonly property var items: {
        const out = [];
        for (const id of Config.o.pinned) {
            const e = DesktopEntries.byId(id);
            if (e) out.push({ key: id, id: id, entry: e, appId: id });
        }
        const seen = new Set(out.map(o => o.id));
        const extra = [];
        for (const t of toplevels) {
            const id = idFor(t);
            if (seen.has(id)) continue;
            seen.add(id);
            extra.push({ key: id, id: id, entry: DesktopEntries.heuristicLookup(t.appId), appId: t.appId });
        }
        if (extra.length) out.push({ key: "__sep", sep: true });
        const stack = Config.o.dockStack ? [{ key: "__stackSep", sep: true }, { key: "__stack", stack: true, appId: "Downloads" }] : [];
        return out.concat(extra, stack);
    }
    readonly property real staticWidth: items.reduce((w, it) => w + (it.sep ? 13 : base) + spacing, -spacing) + pad * 2

    // cursor x in "unmagnified dock" coordinates (avoids a layout feedback loop)
    // Magnification = how strongly (magAmount, springs 0→1 on enter, eases back on leave)
    //                 × where (focusX, glides after the cursor instead of jumping)
    // Both are physics springs, so sweeping in and out mid-animation never hitches.
    SpringValue { id: magSpring; target: hover.hovered ? 1 : 0; stiffness: 320; damping: 24; epsilon: 0.002 }
    SpringValue { id: focusSpring; target: -9999; stiffness: 1500; damping: 77 }   // critically damped glide
    readonly property real magAmount: Math.max(0, magSpring.value)
    readonly property real focusX: focusSpring.value
    Connections {
        target: hover
        function onPointChanged() {
            // cursor x in "unmagnified dock" coordinates (avoids a layout feedback loop)
            if (!hover.hovered) return;
            focusSpring.target = hover.point.position.x - (win.width - win.staticWidth) / 2;
            if (win.magAmount < 0.02) focusSpring.snap();   // entering: start under the cursor
        }
    }

    Item {
        id: hitArea
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: win.shown ? bg.width : win.staticWidth
        // hidden: a 2px strip at the screen edge that reveals the dock
        height: !win.shown ? 2 : bg.height + 6 + (hover.hovered ? win.maxSize - win.base + 4 : 0)
    }

    FxItem {
        id: dock
        anchors.fill: parent
        Velocity { id: vSlide; value: dockSlide.y }
        motion: Qt.vector2d(0, vSlide.velocity)

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered) { hideTimer.stop(); win.revealed = true; }
                else if (win.revealed) hideTimer.restart();
            }
        }

        transform: Translate {
            id: dockSlide
            y: win.shown ? 0 : win.maxSize + 40
            Behavior on y {
                id: by
                RoleAnim { role: by.targetValue === 0 ? "open" : "close"; ms: by.targetValue === 0 ? NaN : 260; speedScaled: by.targetValue === 0; overshootOverride: 1.1 }
            }
        }

        Glass {
            id: bg
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            width: row.width + win.pad * 2
            height: win.base + win.pad * 2 + 2
            radius: 20
        }

        Row {
            id: row
            anchors.bottom: bg.bottom
            anchors.bottomMargin: win.pad + 2
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: win.spacing

            Repeater {
                model: ScriptModel {
                    values: win.items
                    objectProp: "key"
                }

                Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool sep: !!modelData.sep
                    readonly property var wins: sep ? [] : win.windowsFor(modelData.id)
                    readonly property bool running: wins.length > 0
                    readonly property real staticCenter: {
                        let x = win.pad;
                        for (let i = 0; i < index; i++) x += (win.items[i]?.sep ? 13 : win.base) + win.spacing;
                        return x + (sep ? 6.5 : win.base / 2);
                    }
                    readonly property real dist: Math.abs(win.focusX - staticCenter)
                    readonly property real mag: sep ? 0 : win.magAmount * Math.exp(-Math.pow(dist / (win.range * 0.55), 2))
                    readonly property real size: sep ? 13 : win.base + (win.maxSize - win.base) * mag

                    width: size
                    height: sep ? win.base : size
                    anchors.bottom: parent?.bottom

                    // separator
                    Rectangle {
                        visible: cell.sep
                        anchors.centerIn: parent
                        width: 1
                        height: win.base - 8
                        color: Qt.rgba(1, 1, 1, 0.22)
                    }

                    Item {
                        id: iconBox
                        z: 2   // above the cell MouseArea so the jiggle badge gets clicks
                        visible: !cell.sep
                        anchors.fill: parent
                        transform: Translate { id: bounceY }
                        Wiggle { amp: 2.6 }

                        Image {
                            anchors.fill: parent
                            anchors.margins: parent.width * 0.04
                            source: cell.sep ? "" : cell.modelData.stack ? Quickshell.iconPath("folder-download", "folder")
                                  : Quickshell.iconPath(cell.modelData.entry?.icon ?? cell.modelData.appId, "application-x-executable")
                            sourceSize: Qt.size(128, 128)
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }

                        // iOS-style remove badge while jiggling (unpins the app)
                        CircleButton {
                            jiggles: false   // rides along with the icon
                            visible: Config.o.funJiggle && !cell.sep && Config.o.pinned.includes(cell.modelData.id)
                            z: 2
                            x: -4
                            y: -4
                            implicitWidth: 20
                            implicitHeight: 20
                            icon: "remove"
                            iconSize: 14
                            color: Qt.rgba(0.3, 0.3, 0.32, 0.95)
                            onClicked: Config.o.pinned = Config.o.pinned.filter(p => p !== cell.modelData.id)
                        }
                    }

                    // running indicator
                    Rectangle {
                        visible: cell.running
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom
                        anchors.topMargin: 3
                        width: 4
                        height: 4
                        radius: 2
                        color: Qt.rgba(1, 1, 1, 0.8)
                    }

                    // name tooltip
                    Rectangle {
                        visible: !cell.sep && ma.containsMouse
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.top
                        anchors.bottomMargin: 10
                        width: tip.implicitWidth + 20
                        height: 26
                        radius: 8
                        color: Qt.rgba(0.16, 0.16, 0.17, 0.85)
                        border.width: 1
                        border.color: Theme.glassBorder
                        Label {
                            id: tip
                            anchors.centerIn: parent
                            text: cell.modelData.entry?.name ?? cell.modelData.appId ?? ""
                            font.pixelSize: 12
                        }
                    }

                    SequentialAnimation {
                        id: bounce
                        loops: 3
                        NumberAnimation { target: bounceY; property: "y"; to: -22; duration: 230; easing.type: Easing.OutQuad }
                        NumberAnimation { target: bounceY; property: "y"; to: 0; duration: 420; easing.type: Easing.OutBounce }
                    }
                    onRunningChanged: if (running && bounce.running) { bounce.stop(); bounceY.y = 0 }

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        enabled: !cell.sep
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        scale: pressed ? 0.9 : 1
                        onClicked: m => {
                            if (cell.modelData.stack) { Ui.toggleStack((win.screen.width - win.width) / 2 + cell.mapToItem(null, cell.width / 2, 0).x); return; }
                            const e = cell.modelData.entry;
                            if (cell.running && m.button === Qt.LeftButton) {
                                const a = cell.wins.findIndex(w => w.activated);
                                const next = cell.wins[a >= 0 ? (a + 1) % cell.wins.length : 0];
                                if (Apps.isMinimized(next)) Apps.restore(next); else next.activate();
                            } else if (e) {
                                Apps.launch(e);
                                bounce.restart();
                            }
                        }
                    }
                }
            }
        }
    }
}

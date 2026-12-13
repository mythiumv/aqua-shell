pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets
import "../../services/convert.js" as Convert
import "../../services/search.js" as Search
import "../../services/island.js" as IslandJs

// Spotlight: centred search bar that grows into results
PanelWindow {
    id: win
    anchors.top: true
    margins.top: Math.round((screen?.height ?? 1080) * 0.2)
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 680
    implicitHeight: 520
    color: "transparent"
    visible: false
    WlrLayershell.namespace: "aqua-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: card }

    readonly property bool open: Ui.launcherOpen && Ui.onScreen(screenName)
    // the screen this copy lives on, read once: re-reading `screen` in `open` loops when the window maps
    property string screenName: ""
    Component.onCompleted: screenName = screen?.name ?? ""
    property int sel: 0

    // rows: calculator result, apps, web search
    readonly property var calc: Apps.calc(input.text)
    readonly property var conv: Convert.convert(input.text)
    readonly property var apps: Apps.search(input.text)
    // "clip" / "clip <filter>": clipboard history mode
    readonly property bool clipMode: /^clip(\s|$)/.test(input.text)
    onClipModeChanged: if (clipMode) Clip.refresh()
    readonly property var rows: {
        if (clipMode) {
            if (!Clip.loaded) return [];
            const q = input.text.slice(4).trim().toLowerCase();
            const c = Clip.entries.filter(e => !q || e.preview.toLowerCase().includes(q)).map(e => ({
                kind: "clip", line: e.line, thumb: e.thumb ?? "", icon: e.image ? "image" : "content_paste", hint: "↵ paste",
                title: e.image ? "Image · " + e.meta : e.preview, sub: ""
            }));
            return c.length ? c : [{ kind: "info", icon: "content_paste_off", hint: " ", title: "Clipboard is empty", sub: "" }];
        }
        if (input.text.startsWith(">")) {
            const q = input.text.slice(1).trim().toLowerCase();
            return Apps.commands.filter(c => c.name.toLowerCase().includes(q))
                .map(c => ({ kind: "cmd", cmd: c, icon: c.icon, hint: "↵ run", title: c.name, sub: "" }));
        }
        if (!input.text.trim()) return [];
        const r = [];
        const timer = IslandJs.parseTimer(input.text);
        if (timer !== null) r.push({ kind: "timer", seconds: timer, icon: "timer", hint: "↵ start", title: "Start a " + IslandJs.humanTimer(timer) + " timer", sub: "Shows on the Dynamic Island" });
        if (calc !== null) r.push({ kind: "calc", title: String(calc), sub: input.text.trim() + " =" });
        if (conv !== null) r.push({ kind: "calc", title: conv.value, sub: conv.label });
        for (const w of Apps.windows(input.text)) {
            const de = DesktopEntries.heuristicLookup(w.appId);
            r.push({ kind: "window", address: w.address, img: Quickshell.iconPath(de?.icon ?? w.appId, "application-x-executable"), hint: "↵ switch", title: w.title, sub: de?.name ?? w.appId });
        }
        for (const e of apps) r.push({ kind: "app", entry: e, title: e.name, sub: e.genericName || e.comment || "" });
        r.push({ kind: "web", title: "Search the web for “" + input.text.trim() + "”", sub: "DuckDuckGo" });
        return r;
    }
    onRowsChanged: sel = Search.clampSel(sel, rows.length)

    onOpenChanged: {
        if (open) {
            input.text = Ui.launcherQuery;
            Ui.launcherQuery = "";
            visible = true;
            input.forceActiveFocus();
            if (clipMode) Clip.refresh();
        }
    }

    // Super+V while Spotlight is already open: switch mode instead of closing
    Connections {
        target: Ui
        function onLauncherQueryChanged() {
            if (!win.open || !Ui.launcherQuery) return;
            // pressing Super+V again while the clipboard is showing closes it
            if (win.clipMode && Ui.launcherQuery === "clip ") Ui.launcherOpen = false;
            else input.text = Ui.launcherQuery;
            Ui.launcherQuery = "";
        }
    }

    function activate(i) {
        const r = rows[i];
        if (!r || r.kind === "info") return;
        // close first so panels the command opens aren't closed by closeAll()
        if (r.kind === "cmd") { Ui.launcherOpen = false; r.cmd.run(); return; }
        if (r.kind === "clip") { Ui.launcherOpen = false; Clip.paste(r.line); return; }
        if (r.kind === "timer") Countdown.start(r.seconds);
        else if (r.kind === "window") Apps.focusWindow(r.address);
        else if (r.kind === "app") Apps.launch(r.entry);
        else if (r.kind === "calc") Quickshell.clipboardText = r.title;
        else Qt.openUrlExternally(Config.webSearch + encodeURIComponent(input.text.trim()));
        Ui.launcherOpen = false;
    }

    HyprlandFocusGrab {
        active: win.open && win.visible
        windows: [win]
        onCleared: Ui.launcherOpen = false
    }

    FxItem {
        anchors.fill: parent
        Velocity { id: vScale; value: card.scale }
        zoomRate: Qt.vector2d(vScale.velocity / Math.max(0.2, card.scale), vScale.velocity / Math.max(0.2, card.scale))
        zoomCenter: Qt.point((card.x + card.width / 2) / Math.max(1, width), (card.y) / Math.max(1, height))
        Glass {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            width: 640
            height: 58 + (list.count > 0 ? list.height + 17 : 0)
            radius: 22
            clip: true
            Behavior on height { Spring { ms: 420; speedScaled: false } }

            transformOrigin: Item.Top
            scale: win.open ? 1 : 0.92
            opacity: win.open ? 1 : 0
            Behavior on scale { id: bs; RoleAnim { role: bs.targetValue === 1 ? "open" : "close" } }
            Behavior on opacity { id: bo; RoleAnim { role: "fade"; ms: bo.targetValue === 1 ? 160 : 200; speedScaled: bo.targetValue !== 1 } }
            onOpacityChanged: if (opacity === 0 && !win.open) win.visible = false

            // search field
            RowLayout {
                id: field
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 58
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 12

                Icon { icon: "search"; size: 24; color: Theme.textDim }
                TextInput {
                    id: input
                    Layout.fillWidth: true
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 22
                    selectionColor: Theme.accent
                    selectedTextColor: "white"
                    clip: true

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !input.text
                        text: "Spotlight Search"
                        color: Theme.textFaint
                        font: input.font
                    }

                    onTextChanged: win.sel = 0
                    Keys.onPressed: e => Sfx.type(e)
                Keys.onEscapePressed: Ui.launcherOpen = false
                    Keys.onReturnPressed: win.activate(win.sel)
                    Keys.onEnterPressed: win.activate(win.sel)
                    Keys.onUpPressed: win.sel = Math.max(0, win.sel - 1)
                    Keys.onDownPressed: win.sel = Math.min(win.rows.length - 1, win.sel + 1)
                    // Delete at the end of the text removes the selected clipboard entry
                    Keys.onDeletePressed: e => {
                        const r = win.rows[win.sel];
                        if (r?.kind === "clip" && input.cursorPosition === input.text.length) Clip.remove(r.line);
                        else e.accepted = false;
                    }
                    Keys.onTabPressed: win.sel = (win.sel + 1) % Math.max(1, win.rows.length)
                }
            }

            Rectangle {
                anchors.top: field.bottom
                width: parent.width
                height: 1
                color: Qt.rgba(1, 1, 1, 0.08)
                visible: list.count > 0
            }

            RubberBand { flick: list }
            ListView {
                id: list
                anchors.top: field.bottom
                anchors.topMargin: 8
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 8
                height: Math.min(contentHeight, 8 * 48)   // 8 rows, then scroll (clipboard history has up to 50)
                interactive: contentHeight > height
                clip: true
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                spacing: 2
                model: win.rows
                currentIndex: win.sel

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === win.sel
                    width: ListView.view.width
                    height: 46
                    radius: 10
                    color: selected ? Theme.accent : ma.containsMouse ? Theme.hover : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 14
                        spacing: 12

                        Item {
                            implicitWidth: 30
                            implicitHeight: 30
                            IconImage {
                                anchors.fill: parent
                                implicitSize: 30
                                visible: source != ""
                                source: row.modelData.kind === "app" ? Quickshell.iconPath(row.modelData.entry.icon, "application-x-executable") : (row.modelData.img ?? "")
                                asynchronous: true
                            }
                            ClippingRectangle {
                                anchors.fill: parent
                                visible: thumb.status === Image.Ready
                                radius: 6
                                color: "transparent"
                                Image {
                                    id: thumb
                                    anchors.fill: parent
                                    source: row.modelData.thumb ?? ""
                                    sourceSize: Qt.size(60, 60)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                visible: row.modelData.kind !== "app" && !row.modelData.img && thumb.status !== Image.Ready
                                radius: 8
                                color: row.modelData.kind === "calc" ? Theme.orange : Theme.accent
                                border.width: row.selected ? 1 : 0
                                border.color: Qt.rgba(1, 1, 1, 0.5)
                                Icon {
                                    anchors.centerIn: parent
                                    icon: row.modelData.icon || (row.modelData.kind === "calc" ? "calculate" : "travel_explore")
                                    fill: 1
                                    size: 19
                                    color: "white"
                                }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Label {
                                Layout.fillWidth: true
                                text: row.modelData.title
                                textFormat: Text.PlainText   // clipboard previews and window titles are untrusted
                                maximumLineCount: 1
                                elide: Text.ElideRight
                                font.pixelSize: row.modelData.kind === "calc" ? 17 : 14
                                font.weight: Font.DemiBold
                            }
                            Label {
                                Layout.fillWidth: true
                                visible: text !== ""
                                text: row.modelData.sub
                                textFormat: Text.PlainText
                                font.pixelSize: 12
                                color: row.selected ? Qt.rgba(1, 1, 1, 0.8) : Theme.textDim
                            }
                        }
                        Label {
                            visible: row.selected
                            text: row.modelData.hint || (row.modelData.kind === "calc" ? "↵ copy" : "↵ open")
                            font.pixelSize: 12
                            color: Qt.rgba(1, 1, 1, 0.75)
                        }
                    }
                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: win.sel = row.index
                        onClicked: win.activate(row.index)
                    }
                }
            }
        }
    }
}

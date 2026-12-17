pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets
import "../../services/cc.js" as CC
import "../../services/moves.js" as V
import "../../services/motion.js" as M
import "../../services/pwconf.js" as PwConf

AnimatedPanel {
    id: win
    anchors { top: true; right: true }
    margins { top: 6; right: 8 }
    contentWidth: 336
    contentHeight: col.implicitHeight + 24   // the card's resting height (the card itself morphs)
    open: Ui.ccOpen && Ui.onScreen(screenName)
    origin: Item.TopRight
    onDismissed: Ui.ccOpen = false
    // Signature moves (Theme.move): only the CC takes part this phase
    moves: ["glassMorph", "cascade", "reveal", "elasticReflow"]
    // with a backdrop (reveal) the CC goes on the layer above it
    WlrLayershell.layer: moveOn("reveal") ? WlrLayer.Overlay : WlrLayer.Top

    // ── cascade (AnimatedPanel): rows enter top first once the panel passes showAt; all leave together ──
    readonly property var rows: V.rowsOf(slots)
    rowCount: slots.reduce((m, s) => Math.max(m, (rows[s.id] ?? 0) + 1), 0)
    // ── elastic reflow: edit-mode tiles move one after another on the style's spring ──
    readonly property var reflow: moveOn("elasticReflow")
    readonly property var reflowCurve: reflow ? M.springToBezier(reflow.spring.response, reflow.spring.ratio) : null
    // the button it was opened from, mapped from screen into window coords (window: top 6, right 8)
    readonly property var sourceOnScreen: V.sourceFor(screenName, Ui.ccSource, Ui.ccSourceScreen, Ui.ccButtonRect)
    source: sourceOnScreen && screen ? { x: sourceOnScreen.x - (screen.width - 8 - width), y: sourceOnScreen.y - 6,
                                         w: sourceOnScreen.w, h: sourceOnScreen.h } : null

    // Edit mode: tiles jiggle, drag to reorder, − removes, + adds back. Tiles never fire while editing.
    property bool editing: false
    Connections { target: Ui; function onCcOpenChanged() {
        if (Ui.ccOpen) return;
        win.editing = false;
        if (win.dragOrder) { Config.o.ccTiles = win.dragOrder; win.dragOrder = null; }   // closed mid-drag: keep what was shown
    } }

    readonly property var names: ({ connectivity: "Network", focus: "Focus", awake: "Keep Awake", record: "Screen Record", power: "Shut Down", sound: "Sound", lab: "Audio Lab", media: "Now Playing" })
    readonly property var saved: CC.clean(Config.o.ccTiles)
    property var dragOrder: null   // live order while dragging; saved once on release
    readonly property var ids: dragOrder ?? saved
    readonly property var shown: ids.filter(id => id !== "media" || editing || !!Media.active)
    readonly property var slots: CC.ccLayout(shown, 312, 10)
    readonly property var hidden: Object.keys(CC.SIZES).filter(id => ids.indexOf(id) < 0)
    function slotOf(id) { return slots.find(s => s.id === id) ?? null }

    Glass {
        id: card
        readonly property real restRadius: Theme.classic ? Theme.radiusPanel : Theme.radiusPanel + 6
        // Signature move glassMorph: the card grows out of the button it was opened from
        readonly property var gs: V.glassState(win.sourceInBody, { x: 0, y: 0, w: win.contentWidth, h: win.contentHeight, r: restRadius },
                                               win.progress, win.moveOn("glassMorph"))
        x: gs ? gs.x : 0
        y: gs ? gs.y : 0
        width: gs ? gs.w : parent.width
        height: gs ? gs.h : win.contentHeight
        radius: gs ? Math.min(gs.r, gs.h / 2) : restRadius
        clip: !!gs

        Column {
            id: col
            // stays where it rests while the card morphs around it
            x: 12 - card.x; y: 12 - card.y
            opacity: card.gs ? card.gs.content : 1
            width: 312
            spacing: 10

            // ── tiles, placed by ccLayout; they spring to new slots when the order changes ──
            Item {
                id: area
                width: 312
                height: win.slots.reduce((m, s) => Math.max(m, s.y + s.h), 0)
                Behavior on height { Spring {} }

                Repeater {
                    model: Object.keys(CC.SIZES)
                    delegate: Item {
                        id: tile
                        required property string modelData
                        readonly property var slot: win.slotOf(modelData)
                        property bool held: false
                        property point grab
                        property point pointer
                        function drop() {
                            held = false;
                            if (win.dragOrder) { Config.o.ccTiles = win.dragOrder; win.dragOrder = null; }
                        }
                        visible: !!slot
                        z: held ? 100 : 0
                        x: slot?.x ?? 0
                        y: slot?.y ?? 0
                        width: slot?.w ?? 0
                        height: slot?.h ?? 0
                        readonly property int reflowDelay: win.reflow ? win.reflow.delayMs * Math.max(0, win.slots.indexOf(slot)) : 0
                        Behavior on x { SequentialAnimation { PauseAnimation { duration: tile.reflowDelay } Spring { custom: win.reflowCurve } } }
                        Behavior on y { SequentialAnimation { PauseAnimation { duration: tile.reflowDelay } Spring { custom: win.reflowCurve } } }
                        CascadePose { id: cp; panel: win; row: win.rows[tile.modelData] ?? 0 }
                        opacity: cp.opacity
                        transform: [
                            Scale { origin.x: tile.width / 2; origin.y: tile.height / 2; xScale: cp.scale; yScale: cp.scale },
                            Translate { y: tile.held ? 0 : cp.y }
                        ]

                        Item {
                            id: body
                            width: tile.width
                            height: tile.height
                            // follows the pointer while held, wherever the slot moves to
                            x: tile.held ? tile.pointer.x - tile.grab.x - tile.x : 0
                            y: tile.held ? tile.pointer.y - tile.grab.y - tile.y : 0
                            Behavior on x { enabled: !tile.held; Spring { ms: 340 } }
                            Behavior on y { enabled: !tile.held; Spring { ms: 340 } }
                            scale: tile.held ? 1.06 : 1
                            Behavior on scale { Spring { role: "press"; ms: 260; speedScaled: false } }
                            Wiggle { force: win.editing; active: !tile.held; amp: 1.6 }

                            Loader {
                                anchors.fill: parent
                                enabled: !win.editing
                                sourceComponent: ({ connectivity: connectivityTile, focus: focusTile, awake: awakeTile, record: recordTile, power: powerTile, sound: soundTile, lab: labTile, media: mediaTile })[tile.modelData]
                            }

                            // edit mode takes all input: drag to reorder
                            MouseArea {
                                anchors.fill: parent
                                visible: win.editing
                                preventStealing: true
                                cursorShape: tile.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                onPressed: m => { tile.grab = Qt.point(m.x, m.y); tile.pointer = mapToItem(area, m.x, m.y); tile.held = true; }
                                onPositionChanged: m => {
                                    if (!tile.held) return;
                                    tile.pointer = mapToItem(area, m.x, m.y);
                                    // outside the tiles: keep the order, the tile springs back on release
                                    if (tile.pointer.x < 0 || tile.pointer.y < 0 || tile.pointer.x > area.width || tile.pointer.y > area.height) return;
                                    const cx = tile.pointer.x - tile.grab.x + tile.width / 2, cy = tile.pointer.y - tile.grab.y + tile.height / 2;
                                    win.dragOrder = CC.ccTarget(win.ids, win.shown, tile.modelData, cx, cy, 312, 10);
                                }
                                onReleased: tile.drop()
                                onCanceled: tile.drop()
                            }

                            // − badge
                            Rectangle {
                                visible: win.editing && !tile.held
                                // badge + hit area (6 + 3 px) stay inside the 10 px gap, clear of the next column's tile
                                x: -6; y: -6
                                width: 22; height: 22; radius: 11
                                color: "#3a3a3c"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: "white" }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    onClicked: Config.o.ccTiles = win.saved.filter(i => i !== tile.modelData)
                                }
                            }
                        }
                    }
                }
            }

            // ── removed tiles, tap to add back ──
            Flow {
                width: 312
                spacing: 6
                visible: win.editing && win.hidden.length > 0
                Repeater {
                    model: win.hidden
                    delegate: Rectangle {
                        id: chip
                        required property string modelData
                        implicitWidth: chipLabel.implicitWidth + 30
                        implicitHeight: 28
                        radius: 14
                        color: chipMa.containsMouse ? Theme.moduleHover : Theme.module
                        Label {
                            id: chipLabel
                            anchors.centerIn: parent
                            text: "+  " + win.names[chip.modelData]
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        MouseArea { id: chipMa; anchors.fill: parent; hoverEnabled: true; onClicked: Config.o.ccTiles = win.saved.concat([chip.modelData]) }
                    }
                }
            }

            RowLayout {
                width: 312
                CascadePose { id: cpBar; panel: win; row: win.rowCount }
                opacity: cpBar.opacity
                transform: [
                    Scale { origin.x: 156; origin.y: 14; xScale: cpBar.scale; yScale: cpBar.scale },
                    Translate { y: cpBar.y }
                ]
                Rectangle {
                    implicitWidth: editLabel.implicitWidth + 24
                    implicitHeight: 28
                    radius: 14
                    color: win.editing ? Theme.accent : editMa.containsMouse ? Theme.moduleHover : "transparent"
                    Behavior on color { RoleColor { ms: 140; speedScaled: false } }
                    Label {
                        id: editLabel
                        anchors.centerIn: parent
                        text: win.editing ? "Done" : "Edit"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea { id: editMa; anchors.fill: parent; hoverEnabled: true; onClicked: win.editing = !win.editing }
                }
                Item { Layout.fillWidth: true }
                CircleButton {
                    flat: true
                    icon: "settings"
                    iconSize: 18
                    implicitWidth: 28
                    implicitHeight: 28
                    onClicked: Ui.openSettings("")
                }
            }
        }
    }

    Component {
        id: connectivityTile
        Module {
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 11
                spacing: 8
                ConnRow {
                    icon: Net.icon
                    title: Net.title
                    status: Net.status
                    on: Net.connected || (Net.wifi && Net.wifiEnabled)
                    onToggled: if (!Net.wired) Net.toggleWifi()
                }
                ConnRow {
                    icon: "bluetooth"
                    title: "Bluetooth"
                    status: Bt.status
                    on: Bt.enabled
                    enabled_: Bt.available
                    onToggled: Bt.toggle()
                }
                ConnRow {
                    icon: Audio.micMuted ? "mic_off" : "mic"
                    title: "Microphone"
                    status: Audio.micMuted ? "Muted" : "On"
                    on: !Audio.micMuted
                    onToggled: Audio.toggleMic()
                }
            }
        }
    }
    Component {
        id: focusTile
        BigToggle {
            icon: "dark_mode"
            title: "Focus"
            status: Config.o.dnd ? "Do Not Disturb" : "Off"
            on: Config.o.dnd
            onColor: Theme.indigo
            onToggled: Config.o.dnd = !Config.o.dnd
        }
    }
    Component {
        id: awakeTile
        BigToggle {
            icon: "coffee"
            title: "Keep Awake"
            status: Ui.keepAwake ? "On" : "Off"
            on: Ui.keepAwake
            onColor: Theme.orange
            onToggled: Ui.keepAwake = !Ui.keepAwake
        }
    }
    Component {
        id: recordTile
        BigToggle {
            icon: "radio_button_checked"
            title: "Record"
            status: Recorder.recording ? "Recording…" : Recorder.available ? "Off" : "Not installed"
            on: Recorder.recording
            onColor: Theme.red
            onToggled: Recorder.toggle()
        }
    }
    Component {
        id: powerTile
        BigToggle {
            icon: "power_settings_new"
            title: "Shut Down"
            status: "Asks first"
            onToggled: { Ui.ccOpen = false; Ui.confirm = "shutdown"; }
        }
    }
    Component {
        id: soundTile
        Module {
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "Sound"; font.pixelSize: 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Label {
                        text: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"
                        font.pixelSize: 12
                        color: Theme.textDim
                        font.features: ({ "tnum": 1 })
                    }
                    // chevron: per-app Volume Mixer (shows how many apps are playing)
                    Rectangle {
                        implicitWidth: mixRow.implicitWidth + 8
                        implicitHeight: 20
                        radius: 10
                        color: mixMa.containsMouse ? Theme.hover : "transparent"
                        RowLayout {
                            id: mixRow
                            anchors.centerIn: parent
                            spacing: 1
                            Label { visible: Audio.apps.length > 0; text: Audio.apps.length; font.pixelSize: 11; color: Theme.textDim }
                            Icon { icon: "chevron_right"; size: 16; color: Theme.textDim }
                        }
                        MouseArea {
                            id: mixMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            enabled: !win.editing
                            onClicked: Ui.toggleMixer()
                        }
                    }
                }
                Slider {
                    Layout.fillWidth: true
                    icon: Audio.icon
                    to: Audio.volumeMax
                    value: Audio.muted ? 0 : Audio.volume
                    onMoved: v => Audio.setVolume(v)
                }
            }
        }
    }
    Component {
        id: labTile
        Module {
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                anchors.leftMargin: 12
                spacing: 6
                // header: opens Settings → Audio Lab
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 18
                    Label { anchors.verticalCenter: parent.verticalCenter; text: "Audio Lab"; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Rectangle {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 24; implicitHeight: 20; radius: 10
                        color: labMa.containsMouse ? Theme.hover : "transparent"
                        Icon { anchors.centerIn: parent; icon: "chevron_right"; size: 16; color: Theme.textDim }
                        MouseArea { id: labMa; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: Ui.openSettings("lab") }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    LabPill {
                        icon: "cast_connected"
                        text: "Share"
                        on: Audio.shareOn
                        onClicked: Config.o.shareOn = !Config.o.shareOn
                    }
                    LabPill {
                        icon: "graphic_eq"
                        text: Audio.fxOn ? PwConf.MIC_FX[Config.o.micFx].short : "Effect"
                        on: Audio.fxOn
                        onColor: Theme.orange
                        onClicked: Audio.toggleFx()
                        onStepped: d => Audio.stepFx(d)
                    }
                    LabPill {
                        icon: "tune"
                        text: Audio.eqOn ? (PwConf.EQ_PRESETS[PwConf.presetOf(Audio.eqGains)]?.short ?? "Custom") : "EQ"
                        on: Audio.eqOn
                        onColor: Theme.indigo
                        onClicked: Config.o.eqOn = !Config.o.eqOn
                        onStepped: d => Audio.stepEq(d)
                    }
                }
            }
        }
    }
    Component {
        id: mediaTile
        Module {
            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 11
                ClippingRectangle {
                    implicitWidth: 52
                    implicitHeight: 52
                    radius: 14
                    color: "#2c2c2e"
                    Image {
                        anchors.fill: parent
                        source: Media.active?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(128, 128)
                    }
                }
                ColumnLayout {
                    spacing: 1
                    Layout.fillWidth: true
                    Label { text: Media.active?.trackTitle || "Not Playing"; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Label { text: Media.active?.trackArtist || Media.active?.identity || ""; font.pixelSize: 12; color: Theme.textDim; Layout.fillWidth: true }
                }
                CircleButton { flat: true; icon: "fast_rewind"; iconSize: 22; onClicked: Media.active?.previous() }
                CircleButton { flat: true; icon: Media.playing ? "pause" : "play_arrow"; iconSize: 26; onClicked: Media.active?.togglePlaying() }
                CircleButton { flat: true; icon: "fast_forward"; iconSize: 22; onClicked: Media.active?.next() }
            }
        }
    }
}

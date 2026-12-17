pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets
import "../../services/moves.js" as V

// Dynamic Island: a black pill in the middle of the menu bar that morphs between states
PanelWindow {
    id: win
    anchors.top: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 480
    implicitHeight: Config.o.funLiquidIsland ? 460 : (Config.o.islandLyrics ? 290 : 200)   // +lyrics block
    visible: Config.o.islandEnabled
    color: "transparent"
    WlrLayershell.namespace: "aqua-island"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region { item: pill; Region { item: win.split ? (win.carded ? hoverZone : card) : null } }

    property var peek: null
    readonly property Item pillItem: pill   // the bar's cut-out follows it

    readonly property var o: Config.o
    readonly property string mode: (o.islandOsd && osdTimer.running) ? "osd"
        : (o.islandNotifs && peekTimer.running && peek) ? "notif"
        : (Ui.islandExpanded && Media.active) ? "player"
        : Countdown.running ? "timer"
        : (o.islandMedia && Media.playing) ? "media"
        : "idle"

    readonly property var sizes: ({
        idle:   { w: 128, h: 26 },
        media:  { w: 232, h: 26 },
        osd:    { w: 300, h: 30 },
        notif:  { w: 360, h: 40 },
        timer:  { w: 176, h: 26 },
        player: { w: 400, h: 152 + (Lyrics.available ? 70 + 12 : 0) }   // 70 = LyricsBlock.blockH
    })

    onModeChanged: {
        heldMode = _lastMode; _lastMode = mode;   // islandSplit: the size the pill holds
        if (!Media.active) Ui.islandExpanded = false;
    }

    // privacy dot: green = microphone, orange = screen shared / recorded; hidden in transient and expanded modes
    readonly property bool dot: o.islandPrivacy && (Privacy.mic || Privacy.screen) && (mode === "idle" || mode === "media" || mode === "timer")
    readonly property int dotRoom: dot ? 14 : 0

    Timer { id: osdTimer; interval: 1600 }
    Timer { id: peekTimer; interval: 2800 }
    Timer { id: collapseTimer; interval: 700; onTriggered: Ui.islandExpanded = false }

    // ── Liquid island (Fun): see LiquidSim.qml (physics) and shaders/goo.frag (shape) ──
    readonly property bool liquid: o.funLiquidIsland

    // ── signature moves (not with the Liquid island: the goo owns the body) ──
    readonly property var split: liquid ? null : Theme.move("islandSplit")
    readonly property var morph: liquid ? null : Theme.move("islandMorph")
    readonly property var move: morph ?? split     // the clock runs for whichever the style has
    // pill layers: the morph, or the split's timing only around the player (else plain fades)
    function layerMove() { return V.layerMove(morph, split, mode, cardProg.value); }
    // islandSplit: the expanded player is a card under the pill; the card's own content leaves at once
    readonly property bool carded: !!split && mode === "player"
    readonly property var cardMove: split ? Object.assign({}, split, { pillOutDelayMs: 0, pillOutMs: split.inMs }) : null
    // the pill keeps its size while its content leaves (HyperOS), then goes back to idle
    property bool pillHold: false
    onCardedChanged: { pillHold = carded && (split?.pillOutDelayMs ?? 0) > 0; if (pillHold) pillHoldTimer.restart(); }
    Timer { id: pillHoldTimer; interval: (win.split?.pillOutDelayMs ?? 0) + (win.split?.pillOutMs ?? 0); onTriggered: win.pillHold = false }
    // the size the pill holds is the one it had before the player opened
    property string heldMode: "idle"
    property string _lastMode: "idle"
    readonly property string pillMode: carded ? (pillHold ? heldMode : "idle") : mode
    property real moveNow: 0
    readonly property bool moveRunning: moveClock.running
    onMoveChanged: kick()   // new params (style / speed): settle everything from now
    function kick() {
        moveNow = Date.now(); moveClock.running = true;
        moveStop.interval = Math.max(V.contentDoneAt(morph), V.contentDoneAt(split), V.contentDoneAt(cardMove)) + 50;
        moveStop.restart();
    }
    FrameAnimation { id: moveClock; onTriggered: win.moveNow = Date.now() }
    Timer { id: moveStop; onTriggered: { win.moveNow = Date.now(); moveClock.running = false } }
    LiquidSim {
        id: goo
        cx: win.width / 2
        cy: pill.y + pill.height / 2
        pw: pill.width
        ph: pill.height
        areaW: win.width
        areaH: win.height
        dragging: drag.active
        tx: drag.translation.x
        ty: drag.translation.y
    }

    // ── Party island (Fun): always glowing; faster colours and a beat-like pulse while music plays ──
    readonly property bool party: o.funPartyIsland && !Theme.classic
    readonly property bool partyHot: party && Media.playing
    property real partyHue: 0
    NumberAnimation on partyHue {
        running: win.party
        from: 0; to: 1
        duration: win.partyHot ? 3200 : 9000
        loops: Animation.Infinite
    }

    Connections {
        target: Audio
        function onTouched() { if (!Ui.ccOpen) osdTimer.restart() }
    }
    Connections {
        target: Notifs
        function onArrived(n) { win.peek = n; peekTimer.restart() }
    }

    FxItem {
    id: fx
    anchors.fill: parent
    Velocity { id: vW; value: pill.width }
    Velocity { id: vH; value: pill.height }
    zoomRate: Qt.vector2d(vW.velocity / Math.max(1, pill.width), vH.velocity / Math.max(1, pill.height))
    zoomCenter: Qt.point((pill.x + pill.width / 2) / Math.max(1, width), (pill.y + pill.height / 2) / Math.max(1, height))

    // neon glow behind the pill (Party island)
    Item {
        id: glow
        anchors.centerIn: pill
        width: pill.width + 16
        height: pill.height + 16
        visible: win.party
        opacity: 0
        Behavior on opacity { RoleAnim { role: "fade"; ms: 400; speedScaled: false } }
        Component.onCompleted: opacity = Qt.binding(() => win.party ? 1 : 0)
        scale: pill.scale

        Rectangle {
            id: glowShape
            anchors.fill: parent
            anchors.margins: 4
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.hsla(win.partyHue, 1, 0.6, 1) }
                GradientStop { position: 0.33; color: Qt.hsla((win.partyHue + 0.33) % 1, 1, 0.6, 1) }
                GradientStop { position: 0.66; color: Qt.hsla((win.partyHue + 0.66) % 1, 1, 0.6, 1) }
                GradientStop { position: 1.0; color: Qt.hsla(win.partyHue, 1, 0.6, 1) }
            }
            layer.enabled: win.party
            layer.effect: MultiEffect { blurEnabled: true; blur: 0.8; blurMax: 28; autoPaddingEnabled: true }
            // idle: slow breathing; playing: ~143 bpm beat with a sharp attack
            SequentialAnimation on opacity {
                running: win.party
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: win.partyHot ? 70 : 1400; easing.type: win.partyHot ? Easing.OutQuad : Easing.InOutSine }
                NumberAnimation { to: win.partyHot ? 0.45 : 0.55; duration: win.partyHot ? 350 : 1400; easing.type: win.partyHot ? Easing.OutCubic : Easing.InOutSine }
            }
        }
    }

    // the island's body in Liquid mode: pill + tail + droplet as one gooey shape
    ShaderEffect {
        id: gooShape
        anchors.fill: parent
        visible: win.liquid
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property vector4d box: Qt.vector4d(goo.cx, goo.cy, pill.width / 2, pill.height / 2)
        readonly property real rad: pill.radius
        readonly property real pillBottom: pill.y + pill.height
        // teardrop while attached: wide base → pinched neck → round blob at the tip
        readonly property real f: Math.min(1, goo.s / goo.tearAt)
        readonly property bool tail: goo.attached && (goo.s > 0.5 || Math.abs(goo.bx) > 0.5)
        readonly property real rBase: pill.height / 2 * (1 - 0.35 * f)
        readonly property real rNeck: 9 - 5.5 * f
        // the neck runs from inside the pill right into the blob's centre, narrowing to rNeck there
        readonly property vector4d cap: Qt.vector4d(goo.cx, pillBottom - rBase, goo.cx + goo.bx, pillBottom + goo.s - goo.tipR)
        readonly property vector2d capR: tail ? Qt.vector2d(rBase, rNeck) : Qt.vector2d(0, 0)
        readonly property vector3d drop: goo.attached
            ? (tail ? Qt.vector3d(goo.cx + goo.bx, pillBottom + goo.s - goo.tipR, goo.tipR) : Qt.vector3d(0, 0, 0))
            : Qt.vector3d(goo.dx, goo.dy, goo.dr)
        // how far the smooth union reaches: tight on the tail's tip, long and stringy for a loose droplet
        readonly property real reach: goo.attached ? 14 : 26
        fragmentShader: Qt.resolvedUrl("../../shaders/goo.frag.qsb")
    }

    // ── islandSplit: the expanded player as a card under the pill (HyperOS 3/4, One UI 9.5) ──
    SpringValue { id: cardProg; target: win.carded ? 1 : 0; raw: true; epsilon: 0.002
                  stiffness: win.split ? win.split.spring.stiffness : 300; damping: win.split ? win.split.spring.damping : 30 }
    Rectangle {
        id: card
        readonly property var from: ({ x: (win.width - win.sizes.idle.w) / 2, y: pill.y, w: win.sizes.idle.w, h: win.sizes.idle.h })
        readonly property var g: V.splitCard(from, { x: (win.width - win.sizes.player.w) / 2, w: win.sizes.player.w, h: win.sizes.player.h },
                                             cardProg.value, win.split?.gap ?? 6)
        visible: !!win.split && cardProg.value > 0.002
        x: g.x; y: g.y; width: g.w; height: g.h
        radius: Math.min(height / 2, 32)
        color: "black"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.06)
        clip: true
    }
    // while the card is open, one hover zone covers the pill, the gap and the card: the pill
    // shrinking from under the pointer (or crossing the gap) doesn't count as leaving
    Item {
        id: hoverZone
        visible: win.carded
        x: Math.min(pill.x, card.x); y: pill.y
        width: Math.max(pill.x + pill.width, card.x + card.width) - x
        height: card.y + card.height - y
        HoverHandler {
            enabled: win.carded
            onHoveredChanged: {
                if (hovered) collapseTimer.stop();
                else if (Ui.islandExpanded) collapseTimer.restart();
            }
        }
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: 3
        readonly property bool hovered: hover.hovered
        readonly property int grow: hovered && (win.pillMode === "idle" || win.pillMode === "media") ? 8 : 0
        readonly property real tw: win.sizes[win.pillMode].w + grow + win.dotRoom
        readonly property real th: win.sizes[win.pillMode].h + grow / 4
        // morphs between states with the spring; Liquid mode adds jelly on top
        // physics springs (velocity carries through interruptions, e.g. OSD during a morph)
        SpringValue { id: springW; target: pill.tw; raw: !!win.morph
                      stiffness: win.morph ? win.morph.spring.stiffness : _r.stiffness; damping: win.morph ? win.morph.spring.damping : _r.damping }
        SpringValue { id: springH; target: pill.th; raw: !!win.morph
                      stiffness: win.morph ? win.morph.spring.stiffness : _r.stiffness; damping: win.morph ? win.morph.spring.damping : _r.damping }
        readonly property real baseW: springW.value
        readonly property real baseH: springH.value
        width: Math.max(40, baseW + goo.jw)
        height: Math.max(18, baseH + goo.jh)
        radius: Math.min(height / 2, 32)
        // Liquid mode: the goo shader draws the body, this only holds the content
        color: win.liquid ? "transparent" : "black"
        border.width: win.liquid ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        DragHandler {
            id: drag
            target: null
            enabled: win.liquid && win.mode !== "player"
        }

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered) collapseTimer.stop();
                else if (Ui.islandExpanded && !win.carded) collapseTimer.restart();   // carded: the zone decides
            }
        }
        TapHandler {
            onTapped: {
                if (win.mode === "notif") { Ui.toggleNC(); peekTimer.stop(); }
                else if (win.mode !== "player" && win.mode !== "timer" && Media.active) Ui.islandExpanded = true;
            }
        }

        // ── compact media: art left, bars right ──
        Item {
            anchors.fill: parent
            // signature move islandMorph: blurred, scaled crossfade (plain fade without it)
            IslandPose { id: pose_media; island: win; shown: win.mode === "media"; moveFn: win.layerMove }
            opacity: pose_media.opacity
            scale: pose_media.scale
            visible: opacity > 0
            layer.enabled: pose_media.blur > 0.05
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 16; blur: pose_media.blur / 16; autoPaddingEnabled: true }
            Behavior on opacity { enabled: !pose_media.move; RoleAnim { role: "fade" } }

            ClippingRectangle {
                anchors.left: parent.left
                anchors.leftMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                width: 18; height: 18; radius: 5
                color: "#2c2c2e"
                Image {
                    anchors.fill: parent
                    source: Media.active?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(64, 64)
                }
            }
            EqBars {
                anchors.right: parent.right
                anchors.rightMargin: 12 + win.dotRoom
                anchors.verticalCenter: parent.verticalCenter
                barHeight: 12
                color: Theme.green
                playing: Media.playing
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 7; height: 7; radius: 3.5
            color: Privacy.screen ? Theme.orange : Theme.green
            opacity: win.dot ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { RoleAnim { role: "fade" } }
            Behavior on color { RoleColor { role: "fade" } }
        }

        // ── timer: progress ring left, time right; hover swaps the label for pause / cancel ──
        Item {
            anchors.fill: parent
            // signature move islandMorph: blurred, scaled crossfade (plain fade without it)
            IslandPose { id: pose_timer; island: win; shown: win.mode === "timer"; moveFn: win.layerMove }
            opacity: pose_timer.opacity
            scale: pose_timer.scale
            visible: opacity > 0
            layer.enabled: pose_timer.blur > 0.05
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 16; blur: pose_timer.blur / 16; autoPaddingEnabled: true }
            Behavior on opacity { enabled: !pose_timer.move; RoleAnim { role: "fade" } }

            Canvas {
                id: ring
                anchors.left: parent.left
                anchors.leftMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                width: 16; height: 16
                readonly property real p: Countdown.progress
                onPChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.lineWidth = 2.4;
                    c.lineCap = "round";
                    c.strokeStyle = Qt.rgba(1, 0.62, 0.04, 0.25);
                    c.beginPath(); c.arc(8, 8, 6.2, 0, 2 * Math.PI); c.stroke();
                    c.strokeStyle = Theme.orange;
                    c.beginPath(); c.arc(8, 8, 6.2, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * p); c.stroke();
                }
            }
            Label {
                anchors.left: ring.right
                anchors.leftMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                visible: !hover.hovered
                text: Countdown.paused ? "Paused" : "Timer"
                color: Theme.textDim
                font.pixelSize: 12
            }
            Row {
                anchors.left: ring.right
                anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                visible: hover.hovered
                spacing: 2
                CircleButton { implicitWidth: 22; implicitHeight: 22; iconSize: 15; flat: true; jiggles: false; icon: Countdown.paused ? "play_arrow" : "pause"; onClicked: Countdown.togglePause() }
                CircleButton { implicitWidth: 22; implicitHeight: 22; iconSize: 15; flat: true; jiggles: false; icon: "close"; onClicked: Countdown.cancel() }
            }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: 12 + win.dotRoom
                anchors.verticalCenter: parent.verticalCenter
                text: Countdown.label
                color: Countdown.paused ? Theme.textDim : Theme.orange
                font.pixelSize: 14
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }
        }

        // ── volume OSD ──
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 14
            spacing: 10
            // signature move islandMorph: blurred, scaled crossfade (plain fade without it)
            IslandPose { id: pose_osd; island: win; shown: win.mode === "osd"; moveFn: win.layerMove }
            opacity: pose_osd.opacity
            scale: pose_osd.scale
            visible: opacity > 0
            layer.enabled: pose_osd.blur > 0.05
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 16; blur: pose_osd.blur / 16; autoPaddingEnabled: true }
            Behavior on opacity { enabled: !pose_osd.move; RoleAnim { role: "fade" } }

            Icon { icon: Audio.icon; size: 17; fill: 1 }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Qt.rgba(1, 1, 1, 0.2)
                Rectangle {
                    height: parent.height
                    radius: 3
                    width: parent.width * (Audio.muted ? 0 : Math.min(1, Audio.volume / Audio.volumeMax))
                    color: Audio.volume > 1.001 && !Audio.muted ? Theme.orange : "white"
                    Behavior on color { RoleColor { role: "tint"; ms: 200 } }
                    Behavior on width { Snap { ms: 140; speedScaled: false } }
                }
            }
            Label {
                text: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"
                font.pixelSize: 12
                color: Theme.textDim
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
                font.features: ({ "tnum": 1 })
            }
        }

        // ── notification peek ──
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 7
            anchors.rightMargin: 16
            spacing: 9
            // signature move islandMorph: blurred, scaled crossfade (plain fade without it)
            IslandPose { id: pose_notif; island: win; shown: win.mode === "notif"; moveFn: win.layerMove }
            opacity: pose_notif.opacity
            scale: pose_notif.scale
            visible: opacity > 0
            layer.enabled: pose_notif.blur > 0.05
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 16; blur: pose_notif.blur / 16; autoPaddingEnabled: true }
            Behavior on opacity { enabled: !pose_notif.move; RoleAnim { role: "fade" } }

            AppIcon {
                size: 28
                source: win.peek ? Notifs.iconFor(win.peek) : ""
            }
            Label {
                text: win.peek?.appName ?? ""
                font.weight: Font.Bold
                font.pixelSize: 13
                Layout.maximumWidth: 110
            }
            Label {
                text: win.peek?.summary ?? ""
                color: Theme.textDim
                font.pixelSize: 13
                Layout.fillWidth: true
            }
        }

        // ── expanded player ──
        Item {
            anchors.fill: parent
            anchors.margins: 16
            // signature move islandMorph: blurred, scaled crossfade (plain fade without it)
            IslandPose { id: pose_player; island: win; shown: win.mode === "player"; moveFn: () => win.split ? win.cardMove : win.morph }
            parent: win.split ? card : pill
            opacity: pose_player.opacity
            scale: pose_player.scale
            visible: opacity > 0
            layer.enabled: pose_player.blur > 0.05
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 16; blur: pose_player.blur / 16; autoPaddingEnabled: true }
            Behavior on opacity { enabled: !pose_player.move; RoleAnim { role: "fade"; ms: win.mode === "player" ? 260 : 100; speedScaled: false } }
            id: player
            readonly property var p: Media.active

            ClippingRectangle {
                id: art
                width: 62; height: 62; radius: 14
                color: "#2c2c2e"
                Image {
                    anchors.fill: parent
                    source: player.p?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(128, 128)
                }
                Icon {
                    anchors.centerIn: parent
                    visible: !(player.p?.trackArtUrl)
                    icon: "music_note"
                    size: 28
                    color: Theme.textDim
                }
            }
            ColumnLayout {
                anchors.left: art.right
                anchors.leftMargin: 12
                anchors.right: eq.left
                anchors.rightMargin: 10
                anchors.verticalCenter: art.verticalCenter
                spacing: 1
                Label {
                    Layout.fillWidth: true
                    text: player.p?.trackTitle || "Not Playing"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: player.p?.trackArtist || player.p?.identity || ""
                    color: Theme.textDim
                    font.pixelSize: 13
                }
            }
            EqBars {
                id: eq
                anchors.right: parent.right
                anchors.top: art.top
                anchors.topMargin: 6
                barHeight: 16
                color: Theme.green
                playing: Media.playing
            }

            // lyrics (Riff): grows open with the same spring as the pill
            Item {
                id: lyricsSlot
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: art.bottom
                SpringValue { id: lyricsH; target: Lyrics.available ? lyricsBlock.blockH + 12 : 0 }
                height: Math.max(0, lyricsH.value)
                clip: true
                LyricsBlock {
                    id: lyricsBlock
                    y: 12
                    width: parent.width
                    height: blockH
                    active: win.mode === "player" && Lyrics.available
                    opacity: Lyrics.available ? 1 : 0
                    Behavior on opacity { RoleAnim { role: "fade" } }
                }
            }

            // progress
            RowLayout {
                id: prog
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: lyricsSlot.bottom
                anchors.topMargin: 10
                spacing: 8
                readonly property real len: player.p?.length ?? 0
                readonly property real pos: player.p?.position ?? 0
                Label { text: Media.fmt(prog.pos); font.pixelSize: 11; color: Theme.textFaint; font.features: ({ "tnum": 1 }) }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 2.5
                    color: Qt.rgba(1, 1, 1, 0.18)
                    Rectangle {
                        height: parent.height
                        radius: 2.5
                        color: Qt.rgba(1, 1, 1, 0.85)
                        width: prog.len > 0 ? parent.width * Math.min(1, prog.pos / prog.len) : 0
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        onClicked: m => {
                            const p = Media.active;
                            if (p?.canSeek && prog.len > 0) p.position = prog.len * Math.max(0, Math.min(1, (m.x - 6) / parent.width));
                        }
                    }
                }
                Label { text: "-" + Media.fmt(prog.len - prog.pos); font.pixelSize: 11; color: Theme.textFaint; font.features: ({ "tnum": 1 }) }
            }

            // controls
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: prog.bottom
                anchors.topMargin: 4
                spacing: 22
                CircleButton { flat: true; icon: "fast_rewind"; iconSize: 24; implicitWidth: 34; implicitHeight: 34; onClicked: Media.active?.previous() }
                CircleButton { flat: true; icon: Media.playing ? "pause" : "play_arrow"; iconSize: 30; implicitWidth: 36; implicitHeight: 36; onClicked: Media.active?.togglePlaying() }
                CircleButton { flat: true; icon: "fast_forward"; iconSize: 24; implicitWidth: 34; implicitHeight: 34; onClicked: Media.active?.next() }
            }
        }
    }
    }
}

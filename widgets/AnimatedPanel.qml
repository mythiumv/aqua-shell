import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import "../services/moves.js" as V

// Layer-shell popup that springs open and snaps shut; closes on outside click / Esc
PanelWindow {
    id: win
    property bool open: false
    // the screen this copy lives on, read once: re-reading `screen` in `open` loops when the window maps
    property string screenName: ""
    Component.onCompleted: screenName = screen?.name ?? ""
    property var grabWith: []
    property int origin: Item.TopRight
    property real slideX: 0
    signal dismissed()
    // Signature moves this panel takes part in (motion.js presets); [] = today's motion only
    property var moves: []
    function moveOn(id) { return V.moveOn(moves, id, Theme.move(id)) }
    // where the panel was opened from, in window coords (null: no source)
    property var source: null
    // 0 → 1 open progress on the style's open/close springs; keeps velocity when reversed
    readonly property real progress: prog.value
    SpringValue { id: prog; role: win.open ? "open" : "close"; target: win.open ? 1 : 0; epsilon: 0.002 }
    // glass morph: the panel's card grows out of the source instead of popping (the panel draws it)
    readonly property bool morphing: !!moveOn("glassMorph") && !!source
    readonly property var sourceInBody: source ? { x: source.x - body.x, y: source.y - body.y, w: source.w, h: source.h } : null
    default property alias content: body.data

    // ── signature move "cascade": rows (CascadePose) enter top first once the panel passes
    // showAt, all leave together. Panels that use it set rowCount (the last row's index + 1).
    readonly property var cas: moveOn("cascade")
    property int rowCount: 0
    property bool casOpening: false
    property real casT0: 0
    property real casNow: 1e9          // long after the last phase: rows rest at their closed pose
    property int casPhase: 0           // bumped before a switch so rows keep their current pose
    function casSwitch(opening) {
        casPhase++;
        casOpening = opening; casT0 = Date.now(); casNow = casT0;
        casStop.interval = V.cascadeDoneAt(Math.max(1, rowCount + 1), cas) + 50;
        casClock.running = true; casStop.restart();
    }
    onProgressChanged: if (cas && open && !casOpening && progress >= cas.showAt) casSwitch(true)
    FrameAnimation { id: casClock; onTriggered: win.casNow = Date.now() }
    Timer { id: casStop; onTriggered: casClock.running = false }   // runs until the last row rests

    // Size of the panel itself. The window adds room on the sides it grows toward,
    // so springy overshoot isn't clipped; that room ignores input (see mask).
    property real contentWidth: 0
    property real contentHeight: 0
    readonly property real room: Theme.wild ? 0.3 : Config.o.funSquash ? 0.14 : moveOn("glassMorph") ? 0.08 : 0.04   // squash overshoots by ~10%; a glass morph ~5%
    readonly property bool growsLeft: origin === Item.TopRight || origin === Item.Right || origin === Item.BottomRight
    readonly property bool growsUp: origin === Item.BottomLeft || origin === Item.Bottom || origin === Item.BottomRight
    readonly property int padX: Math.ceil(contentWidth * room)
    readonly property int padY: Math.ceil(contentHeight * room)
    implicitWidth: contentWidth + padX
    implicitHeight: contentHeight + padY
    // explicit geometry: Region { item } kept a stale size when the content's height animated,
    // so the bottom of the panel stopped taking clicks (and they dismissed it instead)
    mask: Region { x: body.x; y: body.y; width: body.width; height: body.height }

    color: "transparent"
    visible: false
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.namespace: "aqua-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onOpenChanged: {
        if (open) visible = true;
        else if (cas && casOpening) casSwitch(false);
    }

    HyprlandFocusGrab {
        active: win.open && win.visible
        windows: [win, ...win.grabWith]
        onCleared: win.dismissed()
    }

    FxItem {
        id: body
        x: win.growsLeft ? win.width - width : 0
        y: win.growsUp ? win.height - height : 0
        width: win.contentWidth
        height: win.contentHeight > 0 ? win.contentHeight : win.height
        // motion blur follows the real velocity of the pop and slide
        Velocity { id: vScale; value: body.scale }
        Velocity { id: vSlide; value: slide.x }
        motion: Qt.vector2d(vSlide.velocity, 0)
        zoomRate: Qt.vector2d(vScale.velocity / Math.max(0.2, body.scale), vScale.velocity / Math.max(0.2, body.scale))
        zoomCenter: Qt.point((win.origin % 3) / 2, Math.floor(win.origin / 3) / 2)
        focus: true
        Keys.onEscapePressed: win.dismissed()

        transformOrigin: win.origin
        scale: win.open || win.morphing ? 1 : Theme.popFrom
        opacity: win.open ? 1 : 0
        // Fun → Squash & stretch: flattens wide as it lands, springs tall, then settles
        SequentialAnimation {
            id: squash
            NumberAnimation { target: squashS; properties: "xScale"; to: 1.1; duration: Theme.durSpring * 0.22; easing.type: Easing.OutQuad }
            ParallelAnimation {
                NumberAnimation { target: squashS; property: "xScale"; to: 0.95; duration: Theme.durSpring * 0.3; easing.type: Easing.InOutSine }
                NumberAnimation { target: squashS; property: "yScale"; to: 1.06; duration: Theme.durSpring * 0.3; easing.type: Easing.InOutSine }
            }
            ParallelAnimation {
                NumberAnimation { target: squashS; property: "xScale"; to: 1; duration: Theme.durSpring * 0.48; easing.type: Easing.OutBack }
                NumberAnimation { target: squashS; property: "yScale"; to: 1; duration: Theme.durSpring * 0.48; easing.type: Easing.OutBack }
            }
        }
        Connections {
            target: win
            function onOpenChanged() {
                if (win.open && Config.o.funSquash) { squashS.xScale = 1; squashS.yScale = 0.88; squash.restart(); }
            }
        }
        transform: [Scale {
            id: squashS
            origin.x: body.width * (win.origin % 3) / 2
            origin.y: body.height * Math.floor(win.origin / 3) / 2
        }, Translate {
            id: slide
            x: win.open ? 0 : win.slideX
            // direction from targetValue: the animation starts before win.open bindings update
            // (tests/tst_behaviordirection.qml)
            Behavior on x {
                id: bx
                RoleAnim { role: bx.targetValue === 0 ? "open" : "close"; overshootOverride: 1.1 }
            }
        }]
        Behavior on scale {
            id: bs
            RoleAnim { role: bs.targetValue === 1 ? "open" : "close" }
        }
        // Hyprland only blurs pixels above ignore_alpha (0.3), so a long fade makes the frost pop
        // in/out halfway through. Reach full opacity almost at once on open; on close stay solid
        // while shrinking and drop only at the very end.
        Behavior on opacity {
            id: bo
            RoleAnim { role: bo.targetValue === 1 ? "fade" : "fadeOut"; ms: bo.targetValue === 1 ? 60 : NaN; speedScaled: bo.targetValue !== 1; held: bo.targetValue !== 1 }
        }
        onOpacityChanged: if (opacity === 0 && !win.open) win.visible = false
    }
}

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.widgets
import "../../services/visuals.js" as V

PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "black"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "aqua-wallpaper"

    // Parallax (Fun): the wallpaper is 12% larger and glides with the workspace number.
    // The travel is split over the workspaces in use (at least 4 steps), so each switch moves visibly.
    readonly property bool parallax: Config.o.funParallax
    readonly property int ws: Hyprland.focusedWorkspace?.id ?? 1
    readonly property int steps: Math.max(4, ...Hyprland.workspaces.values.map(w => w.id).filter(id => id > 0 && id < 100))
    readonly property real extra: parallax ? width * 0.12 : 0

    FxItem {
        anchors.fill: parent
        invertColors: false   // Classic mode: dither the photo, don't make it a negative
        clip: true

        // Drift: a slow pan and zoom, one cycle every 90 s
        Item {
            id: drift
            anchors.fill: parent
            property real p: 0
            readonly property bool on: Config.o.wallDrift
            NumberAnimation on p { from: 0; to: 1; duration: 90000; loops: Animation.Infinite; running: drift.on }
            transform: [
                Scale {
                    origin.x: drift.width / 2; origin.y: drift.height / 2
                    xScale: drift.on ? 1.08 + 0.025 * Math.sin(2 * Math.PI * drift.p) : 1
                    yScale: xScale
                },
                Translate {
                    x: drift.on ? drift.width * 0.025 * Math.sin(2 * Math.PI * drift.p) : 0
                    y: drift.on ? drift.height * 0.018 * Math.cos(2 * Math.PI * drift.p) : 0
                }
            ]

        WallpaperImage {
            width: parent.width + win.extra
            height: parent.height + win.extra * parent.height / parent.width
            y: -win.extra * parent.height / parent.width / 2
            x: -win.extra * Math.max(0, Math.min(1, (win.ws - 1) / (win.steps - 1)))
            // slower than the workspace slide itself: the background trails behind, like depth
            Behavior on x { NumberAnimation { duration: Math.round(1000 * Theme.speed); easing.type: Easing.OutQuart } }
        }
        }
        // Time-of-day tint: warm at sunrise and sunset, dim blue at night, clear at midday
        Rectangle {
            id: tintRect
            anchors.fill: parent
            visible: Config.o.wallTint
            property var t: ({ r: 0, g: 0, b: 0, a: 0 })
            property bool ready: false   // fade only between real updates, never from a stale colour
            onVisibleChanged: ready = false
            color: Qt.rgba(t.r, t.g, t.b, t.a)
            Behavior on color { enabled: tintRect.ready; ColorAnimation { duration: 4000 } }
            Timer {
                interval: 60000; repeat: true; running: tintRect.visible; triggeredOnStart: true
                onTriggered: { const d = new Date(); tintRect.t = V.tint(d.getHours() + d.getMinutes() / 60); tintRect.ready = true; }
            }
        }
        // Classic mode + built-in wallpaper: the classic 50% grey dot-pattern desktop
        Rectangle {
            anchors.fill: parent
            visible: Theme.classic && !Config.o.wallpaper
            color: "#808080"
        }
    }
}

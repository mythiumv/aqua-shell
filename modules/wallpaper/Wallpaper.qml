import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.widgets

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

        WallpaperImage {
            width: parent.width + win.extra
            height: parent.height + win.extra * parent.height / parent.width
            y: -win.extra * parent.height / parent.width / 2
            x: -win.extra * Math.max(0, Math.min(1, (win.ws - 1) / (win.steps - 1)))
            // slower than the workspace slide itself: the background trails behind, like depth
            Behavior on x { NumberAnimation { duration: Math.round(1000 * Theme.speed); easing.type: Easing.OutQuart } }
        }
        // Classic mode + built-in wallpaper: the classic 50% grey dot-pattern desktop
        Rectangle {
            anchors.fill: parent
            visible: Theme.classic && !Config.o.wallpaper
            color: "#808080"
        }
    }
}

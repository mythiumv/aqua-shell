pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.widgets

// macOS System Settings-style window
FloatingWindow {
    id: win
    title: "System Settings"
    implicitWidth: 940
    implicitHeight: 660
    minimumSize: Qt.size(780, 480)
    color: "transparent"

    onVisibleChanged: if (!visible) Ui.settingsOpen = false

    property string query: ""
    readonly property var pages: [
        { id: "network", title: "Network", icon: "wifi", color: "#0a84ff", keys: "wifi ethernet bluetooth internet" },
        { id: "sound", title: "Sound", icon: "volume_up", color: "#ff375f", keys: "audio volume mixer apps lock output input microphone speaker headphones" },
        { id: "lab", title: "Audio Lab", icon: "graphic_eq", color: "#bf5af2", keys: "share audio mic microphone discord call boost output louder 400 potato effect microwave robot walkie underwater phone equalizer eq bass treble preset footsteps" },
        { sep: true },
        { id: "appearance", title: "Appearance", icon: "palette", color: "#5e5ce6", keys: "accent colour color glass blur font animation speed radius corners animation style motion hyperos ios coloros originos oneui one ui version signature moves choreography backdrop cascade" },
        { id: "wallpaper", title: "Wallpaper", icon: "wallpaper", color: "#32ade6", keys: "background image desktop" },
        { id: "menubar", title: "Menu Bar", icon: "web_asset", color: "#636366", keys: "clock time date telemetry stats cpu gpu ram temperature network workspaces" },
        { id: "island", title: "Dynamic Island", icon: "auto_awesome", color: "#1c1c1e", keys: "island media volume osd notification" },
        { id: "dock", title: "Dock", icon: "dock", color: "#30d158", keys: "dock pinned apps magnification autohide size" },
        { sep: true },
        { id: "notifications", title: "Notifications", icon: "notifications", color: "#ff453a", keys: "focus do not disturb banners mute apps" },
        { id: "lock", title: "Lock Screen", icon: "lock", color: "#8e8e93", keys: "lock idle sleep password screen" },
        { id: "recording", title: "Screen Recording", icon: "videocam", color: "#ff453a", keys: "screen record video capture codec bitrate fps resolution av1 h264 h265 hevc" },
        { id: "mouse", title: "Mouse", icon: "mouse", color: "#8e8e93", keys: "mouse pointer cursor speed sensitivity acceleration scroll natural left handed focus follows theme size" },
        { id: "keyboard", title: "Keyboard", icon: "keyboard", color: "#8e8e93", keys: "shortcuts keybinds hotkeys" },
        { sep: true },
        { id: "fun", title: "Fun", icon: "celebration", color: "#ff9f0a", keys: "motion blur jiggle liquid classic macintosh rainbow party parallax sounds exaggerated" },
        { id: "about", title: "About", icon: "info", color: "#8e8e93", keys: "about system info version" }
    ]
    readonly property var visiblePages: {
        const q = query.trim().toLowerCase();
        if (!q) return pages;
        return pages.filter(p => !p.sep && (p.title.toLowerCase().includes(q) || p.keys.includes(q)));
    }
    readonly property var current: pages.find(p => p.id === Ui.settingsPage) ?? pages[3]
    readonly property var sources: ({
        network: "PageNetwork.qml", sound: "PageSound.qml", lab: "PageAudioLab.qml", appearance: "PageAppearance.qml", wallpaper: "PageWallpaper.qml",
        menubar: "PageMenuBar.qml", island: "PageIsland.qml", dock: "PageDock.qml", notifications: "PageNotifications.qml",
        lock: "PageLock.qml", recording: "PageRecording.qml", mouse: "PageMouse.qml", keyboard: "PageKeyboard.qml", fun: "PageFun.qml", about: "PageAbout.qml"
    })

    FxItem {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Ui.settingsOpen = false

        // window background (translucent: Hyprland frosts what's behind)
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.11, 0.11, 0.12, 0.9)
        }

        // ── sidebar ──
        Rectangle {
            id: sidebar
            width: 236
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            color: Qt.rgba(0.17, 0.17, 0.18, 0.55)
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Qt.rgba(0, 0, 0, 0.4) }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                anchors.topMargin: 16
                spacing: 10

                STextField {
                    Layout.fillWidth: true
                    icon: "search"
                    placeholder: "Search"
                    onEdited: t => win.query = t
                    onAccepted: { if (win.visiblePages.length) Ui.settingsPage = win.visiblePages.find(p => !p.sep).id }
                }

                RubberBand { flick: sideList }
                ListView {
                    id: sideList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 1
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.visiblePages
                    delegate: Item {
                        id: entry
                        required property var modelData
                        width: ListView.view.width
                        height: modelData.sep ? 14 : 30
                        readonly property bool sel: !modelData.sep && modelData.id === win.current.id

                        Rectangle {
                            visible: !!entry.modelData.sep
                            anchors.centerIn: parent
                            width: parent.width - 12
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.07)
                        }
                        Rectangle {
                            visible: !entry.modelData.sep
                            anchors.fill: parent
                            radius: 7
                            color: entry.sel ? Theme.accent : em.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                spacing: 9
                                Rectangle {
                                    implicitWidth: 22
                                    implicitHeight: 22
                                    radius: 6
                                    color: entry.modelData.color ?? "gray"
                                    border.width: entry.modelData.color === "#1c1c1e" ? 1 : 0
                                    border.color: Qt.rgba(1, 1, 1, 0.2)
                                    Icon { anchors.centerIn: parent; icon: entry.modelData.icon ?? ""; size: 15; fill: 1; color: "white" }
                                }
                                Label { Layout.fillWidth: true; text: entry.modelData.title ?? ""; font.pixelSize: 13 }
                            }
                            MouseArea {
                                id: em
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Ui.settingsPage = entry.modelData.id
                            }
                        }
                    }
                }
            }
        }

        // ── content ──
        Item {
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom

            Label {
                id: heading
                x: 28
                y: 18
                text: win.current.title
                font.pixelSize: 20
                font.weight: Font.Bold
            }
            Rectangle {
                anchors.top: heading.bottom
                anchors.topMargin: 14
                width: parent.width
                height: 1
                color: Qt.rgba(0, 0, 0, 0.35)
                opacity: pageFlick.contentY > 2 ? 1 : 0
                Behavior on opacity { RoleAnim { role: "fade"; ms: 150; speedScaled: false } }
            }

            RubberBand { flick: pageFlick }
            Flickable {
                id: pageFlick
                anchors.top: heading.bottom
                anchors.topMargin: 15
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                clip: true
                contentHeight: loader.height + 40
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 4000

                Loader {
                    id: loader
                    x: 28
                    y: 8
                    width: pageFlick.width - 56
                    source: win.sources[win.current.id]
                    onLoaded: { pageFlick.contentY = 0; enter.restart() }

                    ParallelAnimation {
                        id: enter
                        RoleAnim { target: loader; property: "opacity"; from: 0; to: 1; role: "fade"; ms: 180; speedScaled: false }
                        RoleAnim { target: loader; property: "y"; from: 26; to: 8; role: "open"; overshootOverride: Theme.overshoot * 0.8 }
                    }
                }
            }

            // thin scroll indicator
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 3
                y: pageFlick.y + pageFlick.visibleArea.yPosition * pageFlick.height
                width: 5
                radius: 2.5
                height: pageFlick.visibleArea.heightRatio * pageFlick.height
                visible: pageFlick.visibleArea.heightRatio < 1
                color: Qt.rgba(1, 1, 1, 0.25)
                opacity: pageFlick.moving ? 1 : 0.35
                Behavior on opacity { RoleAnim { role: "fade"; ms: 300; speedScaled: false } }
            }
        }
    }
}

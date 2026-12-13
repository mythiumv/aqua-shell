pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets
import qs.modules.menu

// Volume Mixer: output device, master volume and one slider per app playing audio.
// Opened from the CC Sound tile's chevron or a right-click on the bar's volume icon.
AnimatedPanel {
    id: win
    anchors { top: true; right: true }
    margins { top: 6; right: 8 }
    contentWidth: 336
    readonly property real restHeight: col.implicitHeight + 24
    contentHeight: Math.max(card.height, restHeight)
    open: Ui.mixerOpen && Ui.onScreen(screenName)
    origin: Item.TopRight
    onDismissed: Ui.mixerOpen = false
    // the style's CC moves: rows cascade in, the screen behind dims and blurs (shared Backdrop)
    moves: ["cascade", "reveal"]
    WlrLayershell.layer: moveOn("reveal") ? WlrLayer.Overlay : WlrLayer.Top
    rowCount: 5   // header, master, "Apps", apps, settings link

    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.isSink)

    Glass {
        id: card
        width: parent.width
        height: win.restHeight
        Behavior on height { enabled: win.visible && win.progress > 0.99; RoleAnim { role: "resize" } }
        radius: Theme.classic ? Theme.radiusPanel : Theme.radiusPanel + 6

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // ── header: back to the Control Center ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                CascadePose { id: cp0; panel: win; row: 0 }
                opacity: cp0.opacity
                transform: [Scale { origin.x: 156; origin.y: 14; xScale: cp0.scale; yScale: cp0.scale }, Translate { y: cp0.y }]
                CircleButton { flat: true; icon: "chevron_left"; iconSize: 22; implicitWidth: 28; implicitHeight: 28
                               onClicked: { Ui.mixerOpen = false; Ui.toggleCC() } }
                Label { text: "Sound"; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label {
                    text: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"
                    font.pixelSize: 12; color: Theme.textDim; font.features: ({ "tnum": 1 })
                }
            }

            // ── master ──
            Module {
                Layout.fillWidth: true
                implicitHeight: master.implicitHeight + 20
                CascadePose { id: cp1; panel: win; row: 1 }
                opacity: cp1.opacity
                transform: [Scale { origin.x: width / 2; origin.y: height / 2; xScale: cp1.scale; yScale: cp1.scale }, Translate { y: cp1.y }]
                ColumnLayout {
                    id: master
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Slider {
                        Layout.fillWidth: true
                        icon: Audio.icon
                        value: Audio.muted ? 0 : Audio.volume
                        onMoved: v => Audio.setVolume(v)
                    }
                    // output devices (only worth a list with more than one)
                    Repeater {
                        model: win.sinks.length > 1 ? win.sinks : []
                        Rectangle {
                            id: dev
                            required property var modelData
                            readonly property bool current: Pipewire.defaultAudioSink === modelData
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: 8
                            color: dma.containsMouse ? Theme.hover : "transparent"
                            Behavior on color { RoleColor { role: "tint"; ms: 120; speedScaled: false } }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 8
                                Rectangle {
                                    implicitWidth: 22; implicitHeight: 22; radius: 11
                                    color: dev.current ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                                    Behavior on color { RoleColor { role: "tint"; ms: 200 } }
                                    Icon { anchors.centerIn: parent; icon: "speaker"; size: 14; fill: 1 }
                                }
                                Label {
                                    text: dev.modelData.description || dev.modelData.nickname || dev.modelData.name
                                    font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true
                                }
                                Icon {
                                    icon: "check"; size: 16; color: Theme.accent
                                    opacity: dev.current ? 1 : 0
                                    scale: dev.current ? 1 : 0.5
                                    Behavior on opacity { RoleAnim { role: dev.current ? "fade" : "fadeOut" } }
                                    Behavior on scale { RoleAnim { role: "resize" } }
                                }
                            }
                            MouseArea {
                                id: dma
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Pipewire.preferredDefaultAudioSink = dev.modelData
                            }
                        }
                    }
                }
            }

            // ── apps ──
            Label {
                text: "Apps"; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.textDim; Layout.leftMargin: 4
                CascadePose { id: cp2; panel: win; row: 2 }
                opacity: cp2.opacity
                transform: [Scale { origin.x: 0; origin.y: height / 2; xScale: cp2.scale; yScale: cp2.scale }, Translate { y: cp2.y }]
            }
            Module {
                Layout.fillWidth: true
                implicitHeight: appsCol.implicitHeight + 20
                CascadePose { id: cp3; panel: win; row: 3 }
                opacity: cp3.opacity
                transform: [Scale { origin.x: width / 2; origin.y: height / 2; xScale: cp3.scale; yScale: cp3.scale }, Translate { y: cp3.y }]
                ColumnLayout {
                    id: appsCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 12
                    Label {
                        visible: Audio.apps.length === 0
                        opacity: visible ? 1 : 0
                        Behavior on opacity { RoleAnim { role: "fade" } }
                        text: "No apps are playing audio"
                        font.pixelSize: 12; color: Theme.textDim
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 4; Layout.bottomMargin: 4
                    }
                    Repeater {
                        model: Audio.apps
                        AppVolumeRow { Layout.fillWidth: true; metering: win.visible }
                    }
                }
            }

            MenuItem {
                text: "Sound Settings…"; onTriggered: { Ui.mixerOpen = false; Ui.openSettings("sound") }
                CascadePose { id: cp4; panel: win; row: 4 }
                opacity: cp4.opacity
                transform: [Scale { origin.x: width / 2; origin.y: height / 2; xScale: cp4.scale; yScale: cp4.scale }, Translate { y: cp4.y }]
            }
        }
    }
}

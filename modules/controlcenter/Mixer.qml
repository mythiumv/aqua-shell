pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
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
    contentHeight: card.height
    open: Ui.mixerOpen && Ui.onScreen(screenName)
    origin: Item.TopRight
    onDismissed: Ui.mixerOpen = false

    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.isSink)

    Glass {
        id: card
        width: parent.width
        height: col.implicitHeight + 24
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
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 8
                                Rectangle {
                                    implicitWidth: 22; implicitHeight: 22; radius: 11
                                    color: dev.current ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                                    Icon { anchors.centerIn: parent; icon: "speaker"; size: 14; fill: 1 }
                                }
                                Label {
                                    text: dev.modelData.description || dev.modelData.nickname || dev.modelData.name
                                    font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true
                                }
                                Icon { visible: dev.current; icon: "check"; size: 16; color: Theme.accent }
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
            Label { text: "Apps"; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.textDim; Layout.leftMargin: 4 }
            Module {
                Layout.fillWidth: true
                implicitHeight: appsCol.implicitHeight + 20
                ColumnLayout {
                    id: appsCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 12
                    Label {
                        visible: Audio.apps.length === 0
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

            MenuItem { text: "Sound Settings…"; onTriggered: { Ui.mixerOpen = false; Ui.openSettings("sound") } }
        }
    }
}

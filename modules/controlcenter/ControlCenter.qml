import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

AnimatedPanel {
    id: win
    anchors { top: true; right: true }
    margins { top: 6; right: 8 }
    contentWidth: 336
    contentHeight: card.height
    open: Ui.ccOpen
    origin: Item.TopRight
    onDismissed: Ui.ccOpen = false

    Glass {
        id: card
        width: parent.width
        height: col.implicitHeight + 24

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            RowLayout {
                spacing: 10
                Layout.fillWidth: true

                Module {
                    Layout.preferredWidth: 152
                    Layout.preferredHeight: 158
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

                ColumnLayout {
                    spacing: 10
                    Layout.fillWidth: true
                    BigToggle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 74
                        icon: "dark_mode"
                        title: "Focus"
                        status: Config.o.dnd ? "Do Not Disturb" : "Off"
                        on: Config.o.dnd
                        onColor: Theme.indigo
                        onToggled: Config.o.dnd = !Config.o.dnd
                    }
                    BigToggle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 74
                        icon: "coffee"
                        title: "Keep Awake"
                        status: Ui.keepAwake ? "On" : "Off"
                        on: Ui.keepAwake
                        onColor: Theme.orange
                        onToggled: Ui.keepAwake = !Ui.keepAwake
                    }
                }
            }

            Module {
                Layout.fillWidth: true
                implicitHeight: 72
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
                    }
                    Slider {
                        Layout.fillWidth: true
                        icon: Audio.icon
                        value: Audio.muted ? 0 : Audio.volume
                        onMoved: v => Audio.setVolume(v)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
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

            Module {
                Layout.fillWidth: true
                implicitHeight: 72
                visible: !!Media.active
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 11
                    ClippingRectangle {
                        implicitWidth: 52
                        implicitHeight: 52
                        radius: 10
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
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.config
import qs.services
import qs.widgets

// One app in the Volume Mixer: icon (click mutes), name, percent, slider and a live level meter.
// The Mixer animates it in and out; while it leaves (frozen) its streams are gone, so it keeps
// showing the last volume instead of reading dead nodes.
ColumnLayout {
    id: row
    property var app: null          // an Audio.apps entry: { key, name, icon, nodes }
    property bool frozen: false     // the app stopped playing: the row is on its way out
    property real vol: 0
    property bool muted: false
    Binding on vol { when: !row.frozen && !!row.app; value: Audio.appVolume(row.app); restoreMode: Binding.RestoreNone }
    Binding on muted { when: !row.frozen && !!row.app; value: Audio.appMuted(row.app); restoreMode: Binding.RestoreNone }
    spacing: 6

    // loudest of the app's streams, 0–1
    readonly property real level: muted || frozen ? 0 : peaks.reduce((m, p) => Math.max(m, p), 0)
    property var peaks: []
    property bool metering: false   // only while the panel is shown: each monitor is a live PipeWire capture
    Instantiator {
        model: row.frozen || !row.app ? [] : row.app.nodes
        PwNodePeakMonitor {
            required property var modelData
            required property int index
            node: modelData
            enabled: row.metering && !row.frozen
            onPeakChanged: { const a = row.peaks.slice(); a[index] = peak; row.peaks = a; }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Item {
            implicitWidth: 22; implicitHeight: 22
            AppIcon {
                anchors.fill: parent; size: 22; source: row.app?.icon ?? ""
                opacity: row.muted ? 0.4 : 1
                Behavior on opacity { RoleAnim { role: "fade" } }
                // pressed: the style's press spring
                scale: muteMa.pressed ? 0.85 : 1
                Behavior on scale { Spring { role: "press"; ms: 300; speedScaled: false } }
            }
            Icon {
                anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: -3
                icon: "volume_off"; size: 12; fill: 1; color: Theme.red
                opacity: row.muted ? 1 : 0
                scale: row.muted ? 1 : 0.3
                Behavior on opacity { RoleAnim { role: row.muted ? "fade" : "fadeOut" } }
                Behavior on scale { RoleAnim { role: "resize" } }
            }
            MouseArea { id: muteMa; anchors.fill: parent; anchors.margins: -4; enabled: !row.frozen; onClicked: Audio.toggleAppMute(row.app) }
        }
        Label { text: row.app?.name ?? ""; font.pixelSize: 13; elide: Text.ElideRight; Layout.fillWidth: true }
        Label {
            text: row.muted ? "Muted" : Math.round(row.vol * 100) + "%"
            font.pixelSize: 12; color: Theme.textDim; font.features: ({ "tnum": 1 })
        }
    }
    Slider {
        Layout.fillWidth: true
        implicitHeight: 22
        icon: row.muted || row.vol <= 0.001 ? "volume_off" : row.vol < 0.34 ? "volume_mute" : row.vol < 0.67 ? "volume_down" : "volume_up"
        value: row.muted ? 0 : row.vol
        enabled: !row.frozen
        onMoved: v => Audio.setAppVolume(row.app, v)
    }
    // level meter (Windows mixer style)
    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: 11; Layout.rightMargin: 11
        implicitHeight: 3
        radius: 1.5
        color: Qt.rgba(1, 1, 1, 0.08)
        Rectangle {
            height: parent.height
            radius: parent.radius
            width: parent.width * Math.min(1, row.level)
            color: Theme.accent
            // smoothed between peak updates
            Behavior on width { NumberAnimation { duration: 60; easing.type: Easing.OutQuad } }
        }
    }
}

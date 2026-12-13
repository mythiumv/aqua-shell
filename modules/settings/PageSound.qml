pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    spacing: 22
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio && !n.isStream)
    readonly property var sinks: nodes.filter(n => n.isSink)
    readonly property var sources: nodes.filter(n => !n.isSink)

    PwObjectTracker { objects: page.nodes }

    SGroup {
        title: "Output"
        SRow {
            title: "Output volume"
            SSlider { trackWidth: 240; from: 0; to: 1; value: Audio.volume; valueScale: 100; suffix: "%"; onMoved: v => Audio.setVolume(v) }
            SToggle { checked: !Audio.muted; onToggled: Audio.toggleMute() }
        }
        Repeater {
            model: page.sinks
            SRow {
                id: r
                required property var modelData
                title: modelData.description || modelData.nickname || modelData.name
                icon: "speaker"
                iconColor: Pipewire.defaultAudioSink === modelData ? Theme.accent : "#636366"
                Icon { visible: Pipewire.defaultAudioSink === r.modelData; icon: "check"; color: Theme.accent }
                SButton { visible: Pipewire.defaultAudioSink !== r.modelData; text: "Use"; onClicked: Pipewire.preferredDefaultAudioSink = r.modelData }
            }
        }
    }
    SGroup {
        title: "Applications"
        SRow {
            visible: Audio.apps.length === 0
            title: "No apps are playing audio"
        }
        Repeater {
            model: Audio.apps
            SRow {
                id: a
                required property var modelData
                readonly property real vol: Audio.appVolume(modelData)
                readonly property bool muted: Audio.appMuted(modelData)
                title: modelData.name
                SSlider { trackWidth: 200; from: 0; to: 1; value: a.muted ? 0 : a.vol; valueScale: 100; suffix: "%"; onMoved: v => Audio.setAppVolume(a.modelData, v) }
                SToggle { checked: !a.muted; onToggled: Audio.toggleAppMute(a.modelData) }
            }
        }
    }
    SGroup {
        title: "Input"
        SRow {
            title: "Microphone"
            subtitle: Audio.micMuted ? "Muted" : "On"
            SToggle { checked: !Audio.micMuted; onToggled: Audio.toggleMic() }
        }
        Repeater {
            model: page.sources
            SRow {
                id: s
                required property var modelData
                title: modelData.description || modelData.nickname || modelData.name
                icon: "mic"
                iconColor: Pipewire.defaultAudioSource === modelData ? Theme.accent : "#636366"
                Icon { visible: Pipewire.defaultAudioSource === s.modelData; icon: "check"; color: Theme.accent }
                SButton { visible: Pipewire.defaultAudioSource !== s.modelData; text: "Use"; onClicked: Pipewire.preferredDefaultAudioSource = s.modelData }
            }
        }
    }
}

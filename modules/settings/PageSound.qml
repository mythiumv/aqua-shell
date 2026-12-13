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
    readonly property var sources: nodes.filter(n => !n.isSink && n.name !== Audio.potatoName)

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
        SRow {
            title: "Input volume"
            subtitle: Audio.micVolume > 1 ? "Boosted" : ""
            SSlider { trackWidth: 240; from: 0; to: Audio.micMax; value: Audio.micVolume; valueScale: 100; suffix: "%"; onMoved: v => Audio.setMicVolume(v) }
        }
        SRow {
            title: "Lock input volume"
            subtitle: "Puts it back when an app like Discord changes it"
            SToggle { checked: Config.o.micLock; onToggled: Audio.setMicLock(!Config.o.micLock) }
        }
        SRow {
            title: "Boost"
            subtitle: "Lets the input volume go up to 500%"
            SToggle { checked: Config.o.micBoost; onToggled: Config.o.micBoost = !Config.o.micBoost }
        }
        SRow {
            title: "Potato mode"
            subtitle: Config.o.micPotato ? (Audio.potatoNode ? "Apps hear a cheap headset on a bad cable" : "Starting…")
                                         : "Makes your mic sound really bad"
            SToggle { checked: Config.o.micPotato; onToggled: Config.o.micPotato = !Config.o.micPotato }
        }
        Repeater {
            model: page.sources
            SRow {
                id: s
                required property var modelData
                title: modelData.description || modelData.nickname || modelData.name
                icon: "mic"
                iconColor: Audio.source === modelData ? Theme.accent : "#636366"
                Icon { visible: Audio.source === s.modelData; icon: "check"; color: Theme.accent }
                SButton { visible: Audio.source !== s.modelData; text: "Use"; onClicked: Audio.useSource(s.modelData) }
            }
        }
    }
}

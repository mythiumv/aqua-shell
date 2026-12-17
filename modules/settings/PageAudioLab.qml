pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets
import "../../services/pwconf.js" as P

// Audio Lab: share app audio into the mic, mic Boost and effects, 10-band output EQ
ColumnLayout {
    id: page
    spacing: 22

    // a pill you can pick (mic effects, EQ presets)
    component Chip: Rectangle {
        id: chip
        property string text
        property bool selected: false
        signal clicked()
        implicitWidth: chipLabel.implicitWidth + 24
        implicitHeight: 26
        radius: 13
        color: selected ? Theme.accent : cma.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
        Behavior on color { RoleColor { role: "tint"; ms: 160; speedScaled: false } }
        scale: cma.pressed ? 0.94 : 1
        Behavior on scale { Spring { role: "press"; ms: 250; speedScaled: false } }
        Label { id: chipLabel; anchors.centerIn: parent; text: chip.text; font.pixelSize: 12; font.weight: chip.selected ? Font.DemiBold : Font.Normal }
        MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; onClicked: chip.clicked() }
    }
    // full-width content inside a group, with the group's row separator
    component Block: Item {
        id: blk
        default property alias content: inner.data
        property real pad: 12
        Layout.fillWidth: true
        implicitHeight: inner.childrenRect.height + pad * 2
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 12; anchors.rightMargin: 12; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
        Item { id: inner; x: 12; y: blk.pad; width: blk.width - 24; height: childrenRect.height }
    }

    // ── share ──
    // apps playing now, plus ones you picked earlier that aren't playing
    readonly property var shareRows: {
        const rows = Audio.apps.map(a => ({ key: a.key, name: a.name, playing: true }));
        for (const k of (Config.o.shareApps ?? []))
            if (!rows.some(r => r.key === k)) rows.push({ key: k, name: k.charAt(0).toUpperCase() + k.slice(1), playing: false });
        return rows;
    }
    SGroup {
        title: "Share audio into mic"
        footer: "Apps hear it as “Aqua Mic” when their input is set to Default. In Discord, turn off noise suppression or it filters the music out. Don't share the app you're calling in: everyone would hear themselves."
        SRow {
            title: "Share audio"
            subtitle: !Audio.shareOn ? "Plays the apps you pick into your mic, so people in a call hear them"
                    : !Audio._shareMix ? "Starting…"
                    : (Config.o.shareApps ?? []).length ? "Sharing " + (Config.o.shareApps ?? []).length + " app" + ((Config.o.shareApps ?? []).length === 1 ? "" : "s") + " with your voice"
                    : "On: pick the apps below"
            SToggle { checked: Config.o.shareOn; onToggled: Config.o.shareOn = !Config.o.shareOn }
        }
        SRow {
            visible: page.shareRows.length === 0
            title: "Play something to pick it here"
        }
        Repeater {
            model: page.shareRows
            SRow {
                id: sr
                required property var modelData
                title: modelData.name
                subtitle: modelData.playing ? "" : "Not playing"
                SToggle { checked: (Config.o.shareApps ?? []).indexOf(sr.modelData.key) >= 0; onToggled: Audio.toggleShareApp(sr.modelData.key) }
            }
        }
    }

    // ── microphone ──
    SGroup {
        title: "Microphone"
        SRow {
            title: "Boost"
            subtitle: "Lets the input volume (Sound) go up to 500%"
            SToggle { checked: Config.o.micBoost; onToggled: Config.o.micBoost = !Config.o.micBoost }
        }
        SRow {
            title: "Effect"
            subtitle: Audio.fxOn ? (Audio._fxNode ? P.MIC_FX[Config.o.micFx].about : "Starting…") : "Make your mic sound terrible on purpose"
        }
        Block {
            pad: 4
            Flow {
                width: parent.width
                spacing: 8
                bottomPadding: 8
                Chip { text: "Off"; selected: !Audio.fxOn; onClicked: Config.o.micFx = "" }
                Repeater {
                    model: P.MIC_FX_ORDER
                    Chip {
                        required property string modelData
                        text: P.MIC_FX[modelData].label
                        selected: Config.o.micFx === modelData
                        onClicked: Config.o.micFx = modelData
                    }
                }
            }
        }
    }

    // ── output ──
    SGroup {
        title: "Output"
        SRow {
            title: "Boost"
            subtitle: "Lets the output volume go up to 400%. Loud sources can distort past 100%."
            SToggle { checked: Config.o.outBoost; onToggled: Config.o.outBoost = !Config.o.outBoost }
        }
        SRow {
            title: "Boost in accent color"
            subtitle: Config.o.boostAccent ? "Boosted volume shows in your accent color" : "Boosted volume shows in orange"
            SToggle { checked: Config.o.boostAccent; onToggled: Config.o.boostAccent = !Config.o.boostAccent }
        }
    }

    // ── equalizer ──
    readonly property string preset: P.presetOf(Audio.eqGains)
    SGroup {
        title: "Equalizer"
        footer: "Applies to everything you hear. Boosts lower the overall level a little, so nothing clips."
        SRow {
            title: "Equalizer"
            subtitle: !Audio.eqOn ? "10 bands, with presets" : !Audio._eqNode ? "Starting…"
                    : page.preset === "custom" ? "Custom" : P.EQ_PRESETS[page.preset].label
            SToggle { checked: Config.o.eqOn; onToggled: Config.o.eqOn = !Config.o.eqOn }
        }
        Block {
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: P.EQ_ORDER
                    Chip {
                        required property string modelData
                        text: P.EQ_PRESETS[modelData].label
                        selected: page.preset === modelData
                        onClicked: { Audio.setEqGains(P.EQ_PRESETS[modelData].gains); Config.o.eqOn = true; }
                    }
                }
                Chip { visible: page.preset === "custom"; text: "Custom"; selected: true }
            }
        }
        Block {
            EqBands {
                width: parent.width
                gains: Audio.eqGains
                labels: P.EQ_LABELS
                maxDb: P.EQ_MAX_DB
                active: Audio.eqOn
                onBandMoved: (i, db) => Audio.setEqBand(i, db)
            }
        }
    }
}

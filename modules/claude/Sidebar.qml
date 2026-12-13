import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

// Saved Claude Code sessions (terminal ones too), grouped by day, newest first
ColumnLayout {
    id: root
    signal pick(string id, string cwd)
    signal newChat()
    spacing: 8

    function group(ms) {
        const day = 86400000, start = new Date(); start.setHours(0, 0, 0, 0);
        const t = start.getTime();
        return ms >= t ? "Today" : ms >= t - day ? "Yesterday" : ms >= t - 7 * day ? "Previous 7 days" : "Older";
    }

    readonly property var rows: {
        const q = search.text.trim().toLowerCase();
        const out = [];
        let last = "";
        for (const s of Claude.sessions) {
            if (q && !s.title.toLowerCase().includes(q)) continue;
            const g = group(s.updated);
            if (g !== last) { out.push({ header: g }); last = g; }
            out.push(s);
        }
        return out;
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 34
        radius: Theme.radiusModule
        color: newMa.containsMouse ? Theme.moduleHover : Theme.module
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            spacing: 8
            Icon { icon: "add"; size: 18 }
            Label { text: "New chat" }
        }
        MouseArea { id: newMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.newChat() }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 32
        radius: Theme.radiusModule
        color: Theme.module
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 6
            Icon { icon: "search"; size: 16; color: Theme.textDim }
            TextInput {
                id: search
                Layout.fillWidth: true
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 13
                clip: true
                Text { visible: !search.text; text: "Search"; color: Theme.textFaint; font: search.font }
            }
        }
    }

    RubberBand { flick: sessions }
    ListView {
        id: sessions
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 1
        model: root.rows
        delegate: Item {
            id: row
            required property var modelData
            width: ListView.view.width
            height: modelData.header ? 28 : 34
            readonly property bool current: !modelData.header && modelData.id === Claude.state.sessionId

            Label {
                visible: !!row.modelData.header
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                x: 8
                text: row.modelData.header ?? ""
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: Theme.textFaint
            }
            Rectangle {
                visible: !row.modelData.header
                anchors.fill: parent
                radius: 8
                color: row.current ? Theme.pressed : ma.containsMouse ? Theme.hover : "transparent"
                Label {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    text: row.modelData.title ?? ""
                    textFormat: Text.PlainText
                }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: root.pick(row.modelData.id, row.modelData.cwd) }
            }
        }
    }
}

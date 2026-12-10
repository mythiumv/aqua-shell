import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets
import "../../services/claudestream.js" as C

// "Claude wants to use <tool>": Allow once / Always allow (when Claude Code offers a rule) / Deny
Rectangle {
    id: root
    required property var req
    function focusFirst() { allowBtn.forceActiveFocus() }

    implicitHeight: col.implicitHeight + 24
    radius: Theme.radiusModule
    color: Theme.module
    border.width: 1
    border.color: Theme.orange

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8
        RowLayout {
            spacing: 8
            Icon { icon: "front_hand"; size: 18; color: Theme.orange }
            Label { text: "Claude wants to use " + root.req.toolName; font.weight: Font.DemiBold; textFormat: Text.PlainText }
        }
        Label {
            Layout.fillWidth: true
            visible: text !== ""
            text: root.req.description
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Theme.textDim
        }
        // the exact command / full path, never shortened, then what it will actually do
        Label {
            Layout.fillWidth: true
            text: C.toolSummary(root.req.toolName, root.req.input)
            textFormat: Text.PlainText
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideNone
            font.family: "monospace"
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        Rectangle {
            readonly property string preview: C.inputPreview(root.req.toolName, root.req.input)
            visible: preview !== "" && preview !== C.toolSummary(root.req.toolName, root.req.input)
            Layout.fillWidth: true
            implicitHeight: previewText.implicitHeight + 12
            radius: 8
            color: Qt.rgba(0, 0, 0, 0.25)
            Label {
                id: previewText
                x: 8; y: 6
                width: parent.width - 16
                text: parent.preview
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                elide: Text.ElideNone
                font.family: "monospace"
                font.pixelSize: 12
                color: Theme.textDim
            }
        }
        RowLayout {
            spacing: 8
            CardButton { id: allowBtn; text: "Allow once"; tint: Theme.accent; onClicked: Claude.allow(root.req.requestId, root.req.input, null) }
            CardButton {
                visible: root.req.suggestions.length > 0
                text: C.suggestionLabel(root.req.suggestions[0])
                onClicked: Claude.allow(root.req.requestId, root.req.input, root.req.suggestions[0])
            }
            CardButton { text: "Deny"; tint: Theme.red; onClicked: Claude.deny(root.req.requestId, "The user denied this.") }
        }
    }
}

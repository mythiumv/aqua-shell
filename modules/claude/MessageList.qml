import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets
import "../../services/claudestream.js" as C

// Chat transcript: Markdown replies (sanitized), tool cards, collapsed thinking. Follows the end
// unless the user has scrolled up.
ListView {
    id: list
    property bool follow: true

    clip: true
    spacing: 18
    model: Claude.rows   // ListModel edited in place: scroll position and expanded cards survive updates
    boundsBehavior: Flickable.StopAtBounds
    onMovementEnded: follow = atYEnd
    onContentHeightChanged: if (follow) Qt.callLater(positionViewAtEnd)
    onCountChanged: if (follow) Qt.callLater(positionViewAtEnd)

    function focusCard() { footerItem?.focusCard() }

    // the oldest open request (permission, question, plan) waits at the end of the chat
    footer: Item {
        width: list.width
        height: card.item ? card.item.implicitHeight + 20 : 10
        function focusCard() { card.item?.focusFirst() }
        Loader {
            id: card
            y: 10
            width: parent.width
            readonly property var req: Claude.state.pending[0] ?? null
            onReqChanged: {
                if (!req) { source = ""; return; }
                list.follow = true;
                setSource(req.toolName === "AskUserQuestion" ? "QuestionCard.qml" : req.toolName === "ExitPlanMode" ? "PlanCard.qml" : "PermissionCard.qml", { req: req });
            }
        }
    }

    delegate: Item {
        id: msg
        required property string json
        readonly property var modelData: JSON.parse(json)
        width: ListView.view.width
        height: body.implicitHeight

        ColumnLayout {
            id: body
            width: parent.width
            spacing: 10

            // user bubble
            Rectangle {
                visible: msg.modelData.role === "user"
                Layout.alignment: Qt.AlignRight
                Layout.maximumWidth: msg.width * 0.8
                implicitWidth: userText.implicitWidth + 24
                implicitHeight: userText.implicitHeight + 16
                radius: 16
                color: Theme.accent
                TextEdit {
                    id: userText
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, msg.width * 0.8 - 24)
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    text: msg.modelData.role === "user" ? msg.modelData.blocks.map(b => b.text).join("\n") : ""
                    color: "white"
                    font.family: Theme.font
                    font.pixelSize: 14
                }
            }

            // error row
            Label {
                visible: msg.modelData.role === "error"
                Layout.fillWidth: true
                text: msg.modelData.role === "error" ? msg.modelData.blocks[0].text : ""
                color: Theme.red
                textFormat: Text.PlainText
            }

            // assistant blocks
            // count model: streaming into a block updates it in place instead of rebuilding the row
            Repeater {
                model: msg.modelData.role === "assistant" ? msg.modelData.blocks.length : 0
                delegate: Loader {
                    id: blk
                    required property int index
                    readonly property var modelData: msg.modelData.blocks[index]
                    Layout.fillWidth: true
                    sourceComponent: modelData.kind === "text" ? textBlock : modelData.kind === "tool" ? toolBlock : thinkingBlock
                }
            }
        }
    }

    Component {
        id: textBlock
        // one TextEdit per paragraph, with real space between them; sanitized first, then split
        Column {
            id: para
            readonly property var b: parent.modelData
            readonly property var parts: C.paragraphs(C.safeMarkdown(b.text))
            spacing: 10
            Repeater {
                model: para.parts.length   // count model: streaming updates text in place
                delegate: TextEdit {
                    required property int index
                    width: para.width
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.MarkdownText
                    text: para.parts[index] ?? ""
                    color: Theme.text
                    selectionColor: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 14
                }
            }
        }
    }

    Component {
        id: thinkingBlock
        Column {
            readonly property var b: parent.modelData
            property bool expanded: false
            spacing: 4
            Label {
                text: (expanded ? "▾ " : "▸ ") + "Thinking…"
                color: Theme.textFaint
                MouseArea { anchors.fill: parent; onClicked: parent.parent.expanded = !parent.parent.expanded }
            }
            Label {
                visible: parent.expanded && parent.b.text !== ""
                width: parent.width
                text: parent.b.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: Theme.textDim
                font.pixelSize: 12
            }
        }
    }

    Component {
        id: toolBlock
        Rectangle {
            readonly property var b: parent.modelData
            property bool expanded: false
            implicitHeight: col.implicitHeight + 16
            radius: Theme.radiusModule
            color: Theme.module
            ColumnLayout {
                id: col
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6
                RowLayout {
                    spacing: 8
                    Icon { icon: b.isError ? "error" : b.result ? "check_circle" : "pending"; size: 16; color: b.isError ? Theme.red : Theme.textDim }
                    Label { text: b.name; font.weight: Font.DemiBold; textFormat: Text.PlainText }
                    Label { Layout.fillWidth: true; text: C.toolSummary(b.name, b.input); color: Theme.textDim; textFormat: Text.PlainText }
                }
                Label {
                    visible: expanded
                    Layout.fillWidth: true
                    text: JSON.stringify(b.input, null, 2) + (b.result ? "\n\n" + b.result : "")
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideRight
                    maximumLineCount: 30
                    font.family: "monospace"
                    font.pixelSize: 12
                    color: Theme.textDim
                }
            }
            MouseArea { anchors.fill: parent; onClicked: parent.expanded = !parent.expanded }
        }
    }
}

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
        // Smooth writing: text that streams in is released a few characters per frame instead of
        // popping in burst by burst; finished text (history) shows at once.
        Column {
            id: para
            readonly property var b: parent.modelData
            property int shownLen: 0
            Component.onCompleted: shownLen = b.final ? b.text.length : 0
            readonly property bool writing: shownLen < b.text.length || (!b.final && Claude.state.busy)
            readonly property var parts: C.paragraphs(C.safeMarkdown(b.text.slice(0, shownLen)))
            spacing: 10
            Timer {
                interval: 16
                repeat: true
                running: para.shownLen < para.b.text.length
                onTriggered: para.shownLen = C.revealStep(para.b.text, para.shownLen)
            }

            // end-of-reply cursor: a soft pulsing dot that rides along while Claude writes
            readonly property Item lastPara: rep.count ? rep.itemAt(rep.count - 1) : null
            readonly property rect caret: lastPara ? (lastPara.length, lastPara.contentHeight, lastPara.width, lastPara.positionToRectangle(lastPara.length)) : Qt.rect(0, 0, 0, 18)
            Rectangle {
                visible: para.writing
                parent: para.lastPara ?? para
                x: para.caret.x + 4
                y: para.caret.y + para.caret.height / 2 - height / 2
                width: 8; height: 8; radius: 4
                color: Theme.text
                // no glide: the text grows every frame, so a glide would trail behind and cover letters
                SequentialAnimation on opacity {
                    running: para.writing
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 520; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 520; easing.type: Easing.InOutSine }
                }
            }

            Repeater {
                id: rep
                model: para.parts.length   // count model: streaming updates text in place
                delegate: TextEdit {
                    required property int index
                    width: para.width
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.RichText
                    onLinkActivated: link => { if (C.openableLink(link)) Qt.openUrlExternally(link) }
                    HoverHandler { cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
                    text: Claude.mdHtml(para.parts[index] ?? "")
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

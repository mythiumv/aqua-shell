import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

// Message box: Enter sends (also while busy: Claude Code queues it), Shift+Enter is a newline
Rectangle {
    id: root
    default property alias toolbar: tools.data
    implicitHeight: col.implicitHeight + 16
    radius: Theme.radiusModule
    color: Theme.module

    signal tabToCard()
    function focusTools() { tools.children[0]?.focusChip() }
    function focusInput() { input.forceActiveFocus() }

    // typing breaks the text binding, so follow outside changes (New chat, sent) explicitly
    Connections {
        target: Claude
        function onDraftChanged() { if (input.text !== Claude.draft) input.text = Claude.draft }
    }

    function submit() {
        const t = input.text;
        if (!t.trim()) return;
        Claude.send(t);
        Claude.draft = "";
        input.text = "";
    }

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 8
        spacing: 6

        RowLayout { id: tools; Layout.fillWidth: true; spacing: 6; visible: children.length > 0 }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Flickable {
                id: flick
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(input.implicitHeight, 160)
                contentHeight: input.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: input
                    width: flick.width
                    focus: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    color: Theme.text
                    selectionColor: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 14
                    text: Claude.draft
                    onTextChanged: if (text !== Claude.draft) Claude.draft = text
                    onCursorRectangleChanged: if (cursorRectangle.y + cursorRectangle.height > flick.contentY + flick.height) flick.contentY = cursorRectangle.y + cursorRectangle.height - flick.height
                    Keys.onReturnPressed: e => { if (e.modifiers & Qt.ShiftModifier) e.accepted = false; else root.submit(); }
                    Keys.onEnterPressed: root.submit()
                    Keys.onEscapePressed: Ui.claudeOpen = false
                    Keys.onTabPressed: Claude.state.pending.length ? root.tabToCard() : root.focusTools()
                    Text { visible: !input.text; text: "Ask Claude…"; color: Theme.textFaint; font: input.font }
                }
            }
            CircleButton {
                visible: Claude.state.busy
                icon: "stop"
                onClicked: Claude.stop()
            }
            CircleButton {
                icon: "arrow_upward"
                on: input.text.trim() !== ""
                onClicked: root.submit()
            }
        }
    }
}

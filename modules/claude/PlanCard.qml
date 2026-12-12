import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets
import "../../services/claudestream.js" as C

// ExitPlanMode: show the plan; approve (and pick how to continue) or keep planning
Rectangle {
    id: root
    required property var req
    function focusFirst() { approve.forceActiveFocus() }

    implicitHeight: col.implicitHeight + 24
    radius: Theme.radiusModule
    color: Theme.module
    border.width: 1
    border.color: Theme.indigo

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8
        RowLayout {
            spacing: 8
            Icon { icon: "checklist"; size: 18; color: Theme.indigo }
            Label { text: "Claude's plan"; font.weight: Font.DemiBold }
        }
        TextEdit {
            Layout.fillWidth: true
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.RichText
            onLinkActivated: link => { if (C.openableLink(link)) Qt.openUrlExternally(link) }
            HoverHandler { cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
            text: Claude.mdHtml(C.safeMarkdown(root.req.input.plan || ""))
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 14
        }
        RowLayout {
            spacing: 8
            CardButton {
                id: approve
                text: "Approve"
                tint: Theme.accent
                onClicked: { Claude.allow(root.req.requestId, root.req.input, null); Claude.setMode("default"); }
            }
            CardButton {
                text: "Approve, auto-edit"
                onClicked: { Claude.allow(root.req.requestId, root.req.input, null); Claude.setMode("acceptEdits"); }
            }
            CardButton { text: "Keep planning"; onClicked: Claude.deny(root.req.requestId, "Keep planning") }
        }
    }
}

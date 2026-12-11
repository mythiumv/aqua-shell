import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.config
import "../../services/visuals.js" as V
import qs.widgets

Row {
    id: root
    required property var bar
    spacing: 0

    Repeater {
        model: SystemTray.items.values.filter(i => !Config.o.barHiddenTray.includes(V.trayKey(i)))

        BarButton {
            id: btn
            required property SystemTrayItem modelData
            padding: 6

            IconImage {
                source: btn.modelData.icon
                implicitSize: 16
            }

            onClicked: m => {
                if (m.button === Qt.LeftButton && !btn.modelData.onlyMenu) {
                    btn.modelData.activate();
                } else if (m.button === Qt.MiddleButton) {
                    btn.modelData.secondaryActivate();
                } else if (btn.modelData.hasMenu) {
                    const p = btn.mapToItem(null, 0, btn.height);
                    btn.modelData.display(root.bar, p.x, p.y + 6);
                }
            }
            onScrolled: w => btn.modelData.scroll(w.angleDelta.y, false)
        }
    }
}

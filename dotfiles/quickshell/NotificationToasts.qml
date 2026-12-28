import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: NotificationService.popupCount > 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-notifications"
    WlrLayershell.keyboardFocus: NotificationService.hasReplyablePopup
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 10
        right: 12
    }

    implicitWidth: 356
    implicitHeight: Math.max(1, toastColumn.implicitHeight)
    color: "transparent"

    Column {
        id: toastColumn
        width: parent.width
        spacing: 8

        Repeater {
            model: NotificationService.popupModel

            delegate: NotificationCard {
                width: toastColumn.width
                mode: "toast"
            }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    property string popupId: ""
    property string placement: "right" // "right" | "left" | "top-center" | "center" | "top-modal"
    property int cardWidth: 320
    property int cardHeight: 0 // 0 = auto from content implicitHeight
    property int maxCardHeight: 0
    property int cardPadding: 12
    property bool dimBackdrop: false
    property bool exclusiveFocus: false
    property string layerNamespace: "quickshell-popup"
    property bool handleEscape: true
    signal backdropClicked()

    readonly property alias card: cardRect
    default property alias content: contentHost.data

    visible: popupId.length === 0 ? true : (ShellState.activePopup === popupId)

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: layerNamespace
    WlrLayershell.keyboardFocus: visible
        ? (exclusiveFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
        : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    Item {
        id: rootFocusScope
        anchors.fill: parent
        focus: root.visible && root.handleEscape
        Keys.onEscapePressed: {
            if (root.handleEscape)
                ShellState.closeAll();
        }

        // Backdrop click to dismiss
        Rectangle {
            anchors.fill: parent
            color: root.dimBackdrop ? "#66000000" : "transparent"

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    root.backdropClicked();
                    ShellState.closeAll();
                }
            }
        }

        // Popup card
        Rectangle {
            id: cardRect

            readonly property real autoH: contentHost.childrenRect.height + root.cardPadding * 2
            readonly property real resolvedH: root.cardHeight > 0
                ? root.cardHeight
                : (root.maxCardHeight > 0 ? Math.min(root.maxCardHeight, autoH) : autoH)

            width: Math.min(root.cardWidth, Math.max(200, parent.width - 32))
            height: Math.min(resolvedH, Math.max(120, parent.height - Theme.barHeight - 32))

            x: {
                if (root.placement === "left")
                    return 10;
                if (root.placement === "right")
                    return Math.max(10, parent.width - width - 10);
                return Math.round((parent.width - width) / 2);
            }

            y: {
                if (root.placement === "center")
                    return Math.round((parent.height - height) / 2);
                if (root.placement === "top-modal")
                    return 90;
                return Theme.barHeight + 8;
            }

            radius: Theme.radiusLg
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            // Absorb clicks inside card so backdrop does not dismiss
            MouseArea {
                anchors.fill: parent
            }

            Item {
                id: contentHost
                anchors.fill: parent
                anchors.margins: root.cardPadding
            }
        }
    }
}

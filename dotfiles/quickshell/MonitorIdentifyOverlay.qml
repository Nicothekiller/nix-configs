import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var modelData
    screen: modelData
    visible: MonitorService.identifying

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-monitor-identify"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    Rectangle {
        anchors.centerIn: parent
        width: labelCol.implicitWidth + 56
        height: labelCol.implicitHeight + 36
        radius: Theme.radiusLg
        color: Theme.surface
        border.width: 2
        border.color: Theme.accent

        Column {
            id: labelCol
            anchors.centerIn: parent
            spacing: 4

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.modelData ? root.modelData.name : ""
                font.family: Theme.fontMono
                font.pixelSize: 34
                font.bold: true
                color: Theme.accent
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.modelData
                    ? (root.modelData.width + "×" + root.modelData.height)
                    : ""
                font.family: Theme.fontMono
                font.pixelSize: 13
                color: Theme.textMuted
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: NotificationService.popups.length > 0 && !NotificationService.dnd

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 10
        right: 12
    }

    implicitWidth: 340
    implicitHeight: Math.max(1, toastColumn.implicitHeight)
    color: "transparent"

    Column {
        id: toastColumn
        width: parent.width
        spacing: 8

        Repeater {
            model: NotificationService.popups

            delegate: Rectangle {
                required property var modelData

                width: toastColumn.width
                implicitHeight: contentCol.implicitHeight + 20
                radius: Theme.radiusMd
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: contentCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            Layout.fillWidth: true
                            text: modelData.appName
                            elide: Text.ElideRight
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.accent
                        }

                        Text {
                            text: modelData.timestamp
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textDim
                        }
                    }

                    Text {
                        visible: modelData.summary.length > 0
                        Layout.fillWidth: true
                        text: modelData.summary
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.text
                    }

                    Text {
                        visible: modelData.body.length > 0
                        Layout.fillWidth: true
                        text: modelData.body
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotificationService.dismissPopup(modelData)
                }
            }
        }
    }
}

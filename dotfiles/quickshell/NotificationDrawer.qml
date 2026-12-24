import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: ShellState.activePopup === "notifications"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-popup"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: ShellState.closeAll()

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Rectangle {
            width: 350
            height: 420
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.top: parent.top
            anchors.topMargin: Theme.barHeight + 8
            radius: Theme.radiusLg
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "Notifications"
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.text
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: dndLabel.implicitWidth + 12
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: NotificationService.dnd ? Theme.accentBg : Theme.surfaceAlt
                        border.width: 1
                        border.color: NotificationService.dnd ? Theme.accent : Theme.border

                        Text {
                            id: dndLabel
                            anchors.centerIn: parent
                            text: NotificationService.dnd ? "DND On" : "DND"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: NotificationService.dnd ? Theme.accent : Theme.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotificationService.dnd = !NotificationService.dnd
                        }
                    }

                    Rectangle {
                        implicitWidth: clearLabel.implicitWidth + 12
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: clearArea.containsMouse ? Theme.dangerBg : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: clearLabel
                            anchors.centerIn: parent
                            text: "Clear"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: clearArea.containsMouse ? Theme.danger : Theme.textMuted
                        }

                        MouseArea {
                            id: clearArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotificationService.clearAll()
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        visible: NotificationService.history.length === 0
                        anchors.centerIn: parent
                        text: "No notifications"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: Theme.textDim
                    }

                    ListView {
                        anchors.fill: parent
                        clip: true
                        spacing: 6
                        model: NotificationService.history

                        delegate: Rectangle {
                            required property var modelData

                            width: ListView.view.width
                            implicitHeight: itemCol.implicitHeight + 16
                            radius: Theme.radiusSm
                            color: Theme.surfaceAlt
                            border.width: 1
                            border.color: Theme.borderSubtle

                            ColumnLayout {
                                id: itemCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 8
                                spacing: 3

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

                                    Text {
                                        text: "✕"
                                        font.pixelSize: 10
                                        color: closeArea.containsMouse ? Theme.danger : Theme.textDim
                                        MouseArea {
                                            id: closeArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: NotificationService.dismissHistory(modelData)
                                        }
                                    }
                                }

                                Text {
                                    visible: modelData.summary.length > 0
                                    Layout.fillWidth: true
                                    text: modelData.summary
                                    wrapMode: Text.Wrap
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
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

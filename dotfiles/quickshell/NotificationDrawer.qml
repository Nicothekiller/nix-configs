import QtQuick
import QtQuick.Layouts

ShellPopup {
    popupId: "notifications"
    placement: "right"
    cardWidth: 350
    cardHeight: 420

    ColumnLayout {
        anchors.fill: parent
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

            ActionChip {
                text: NotificationService.dnd ? "DND On" : "DND"
                mono: true
                fontSize: 10
                padX: 12
                chipHeight: 24
                active: NotificationService.dnd
                mutedText: !NotificationService.dnd
                onClicked: NotificationService.dnd = !NotificationService.dnd
            }

            ActionChip {
                text: "Clear"
                mono: true
                fontSize: 10
                padX: 12
                chipHeight: 24
                variant: "danger"
                onClicked: NotificationService.clearAll()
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

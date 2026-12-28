import QtQuick
import QtQuick.Layouts

ShellPopup {
    popupId: "notifications"
    placement: "right"
    cardWidth: 360
    cardHeight: 440

    Component.onCompleted: NotificationService.markRead()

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
                fontSize: 10
                padX: 12
                chipHeight: 24
                active: NotificationService.dnd
                mutedText: !NotificationService.dnd
                onClicked: NotificationService.dnd = !NotificationService.dnd
            }

            ActionChip {
                text: "Clear"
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
                visible: NotificationService.historyCount === 0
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
                model: NotificationService.historyModel

                delegate: NotificationCard {
                    width: ListView.view.width
                    mode: "drawer"
                }
            }
        }
    }
}

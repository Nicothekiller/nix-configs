import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications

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

                delegate: Rectangle {
                    id: drawerCard
                    required property int notifId

                    property bool expanded: false

                    readonly property var entry: NotificationService.entryById(notifId)
                    readonly property var notif: entry ? entry.notification : null
                    readonly property int urgency: notif
                        ? notif.urgency
                        : (entry ? entry.urgency : NotificationUrgency.Normal)
                    readonly property bool isCritical: urgency === NotificationUrgency.Critical
                    readonly property bool isLow: urgency === NotificationUrgency.Low
                    readonly property string appName: notif
                        ? (notif.appName || "Notification")
                        : (entry ? entry.appName : "Notification")
                    readonly property string summary: notif
                        ? (notif.summary || "")
                        : (entry ? entry.summary : "")
                    readonly property string body: notif
                        ? (notif.body || "")
                        : (entry ? entry.body : "")
                    readonly property string timestamp: entry ? entry.timestamp : ""
                    readonly property string imageUrl: NotificationService.resolveImage(
                        notif ? notif.image : (entry ? entry.image : "")
                    )
                    readonly property string iconUrl: NotificationService.resolveIcon(
                        notif ? notif.appIcon : (entry ? entry.appIcon : ""),
                        notif ? notif.desktopEntry : (entry ? entry.desktopEntry : "")
                    )
                    readonly property var actionList: NotificationService.visibleActions(notif ? notif.actions : null)
                    readonly property bool hasDefault: NotificationService.hasDefaultAction(notif ? notif.actions : null)
                    readonly property bool canReply: notif !== null && notif.hasInlineReply
                    readonly property real progress: NotificationService.progressValue(
                        notif ? notif.hints : (entry ? entry.hints : null)
                    )

                    width: ListView.view.width
                    implicitHeight: itemCol.implicitHeight + 16
                    radius: Theme.radiusSm
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: isCritical ? Theme.danger : Theme.borderSubtle
                    clip: true

                    // Background click invokes default action when present
                    MouseArea {
                        anchors.fill: parent
                        enabled: drawerCard.hasDefault
                        cursorShape: drawerCard.hasDefault ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: NotificationService.invokeDefaultAction(drawerCard.entry)
                    }

                    // Urgency left accent stripe
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 3
                        color: drawerCard.isCritical
                            ? Theme.danger
                            : (drawerCard.isLow ? Theme.textDim : Theme.accent)
                    }

                    ColumnLayout {
                        id: itemCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 11
                        anchors.rightMargin: 8
                        anchors.topMargin: 8
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            IconImage {
                                visible: drawerCard.iconUrl.length > 0 && drawerThumb.status !== Image.Ready
                                implicitWidth: 13
                                implicitHeight: 13
                                source: drawerCard.iconUrl
                                asynchronous: true
                            }

                            Text {
                                Layout.fillWidth: true
                                text: drawerCard.appName
                                elide: Text.ElideRight
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: drawerCard.isCritical
                                    ? Theme.danger
                                    : (drawerCard.isLow ? Theme.textMuted : Theme.accent)
                            }

                            Rectangle {
                                visible: drawerCard.isCritical
                                implicitWidth: drawerUrgent.implicitWidth + 8
                                implicitHeight: 14
                                radius: 3
                                color: Theme.dangerBg
                                border.width: 1
                                border.color: Theme.danger

                                Text {
                                    id: drawerUrgent
                                    anchors.centerIn: parent
                                    text: "URGENT"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: Theme.danger
                                }
                            }

                            Text {
                                text: drawerCard.timestamp
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                color: Theme.textDim
                            }

                            Rectangle {
                                implicitWidth: 18
                                implicitHeight: 18
                                radius: 4
                                color: closeArea.containsMouse ? Theme.dangerBg : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.pixelSize: 9
                                    color: closeArea.containsMouse ? Theme.danger : Theme.textDim
                                }

                                MouseArea {
                                    id: closeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.dismissHistory(drawerCard.entry)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                visible: drawerCard.imageUrl.length > 0 && drawerThumb.status === Image.Ready
                                Layout.alignment: Qt.AlignTop
                                implicitWidth: 36
                                implicitHeight: 36
                                radius: Theme.radiusSm
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.borderSubtle
                                clip: true

                                Image {
                                    id: drawerThumb
                                    anchors.fill: parent
                                    source: drawerCard.imageUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    visible: drawerCard.summary.length > 0
                                    Layout.fillWidth: true
                                    text: drawerCard.summary
                                    wrapMode: Text.Wrap
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.text
                                }

                                Text {
                                    id: bodyText
                                    visible: drawerCard.body.length > 0
                                    Layout.fillWidth: true
                                    text: NotificationService.sanitizeBody(drawerCard.body)
                                    textFormat: Text.StyledText
                                    linkColor: Theme.accent
                                    wrapMode: Text.Wrap
                                    maximumLineCount: drawerCard.expanded ? 100 : 5
                                    elide: Text.ElideRight
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                    onLinkActivated: link => NotificationService.openLink(link)
                                }

                                Text {
                                    visible: bodyText.truncated || drawerCard.expanded
                                    text: drawerCard.expanded ? "Show less" : "Show more"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    color: expandArea.containsMouse ? Theme.text : Theme.accent

                                    MouseArea {
                                        id: expandArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: drawerCard.expanded = !drawerCard.expanded
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: drawerCard.progress >= 0
                            Layout.fillWidth: true
                            implicitHeight: 4
                            radius: 2
                            color: Theme.surface

                            MouseArea {
                                anchors.fill: parent
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: parent.width * (Math.max(0, drawerCard.progress) / 100.0)
                                radius: 2
                                color: drawerCard.isCritical ? Theme.danger : Theme.accent
                            }
                        }

                        Item {
                            visible: drawerCard.actionList.length > 0
                            Layout.fillWidth: true
                            implicitHeight: drawerActions.implicitHeight

                            MouseArea {
                                anchors.fill: parent
                            }

                            Flow {
                                id: drawerActions
                                width: parent.width
                                spacing: 6

                                Repeater {
                                    model: drawerCard.actionList

                                    delegate: ActionChip {
                                        required property var modelData
                                        text: modelData.text || modelData.identifier
                                        fontSize: 10
                                        padX: 10
                                        chipHeight: 22
                                        onClicked: NotificationService.invokeAction(drawerCard.entry, modelData)
                                    }
                                }
                            }
                        }

                        Item {
                            visible: drawerCard.canReply
                            Layout.fillWidth: true
                            implicitHeight: drawerReplyRow.implicitHeight

                            MouseArea {
                                anchors.fill: parent
                                onClicked: drawerReply.forceActiveFocus()
                            }

                            RowLayout {
                                id: drawerReplyRow
                                width: parent.width
                                spacing: 6

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 26
                                    radius: Theme.radiusSm
                                    color: Theme.surface
                                    border.width: 1
                                    border.color: drawerReply.activeFocus ? Theme.accent : Theme.border

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.IBeamCursor
                                        onClicked: drawerReply.forceActiveFocus()
                                    }

                                    TextInput {
                                        id: drawerReply
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: Theme.text
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        clip: true
                                        selectByMouse: true

                                        onAccepted: {
                                            const msg = text;
                                            text = "";
                                            NotificationService.sendReply(drawerCard.entry, msg);
                                        }

                                        Text {
                                            visible: drawerReply.text.length === 0
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: (drawerCard.notif && drawerCard.notif.inlineReplyPlaceholder)
                                                ? drawerCard.notif.inlineReplyPlaceholder
                                                : "Reply..."
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            color: Theme.textDim
                                        }
                                    }
                                }

                                ActionChip {
                                    text: "Send"
                                    variant: "primary"
                                    fontSize: 10
                                    padX: 10
                                    chipHeight: 26
                                    enabled: drawerReply.text.trim().length > 0
                                    onClicked: {
                                        const msg = drawerReply.text;
                                        drawerReply.text = "";
                                        NotificationService.sendReply(drawerCard.entry, msg);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

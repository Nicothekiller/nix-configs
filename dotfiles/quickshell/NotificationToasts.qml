import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications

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

            delegate: Rectangle {
                id: toastCard
                required property int notifId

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

                width: toastColumn.width
                implicitHeight: contentCol.implicitHeight + 20
                radius: Theme.radiusMd
                color: Theme.surface
                border.width: 1
                border.color: isCritical ? Theme.danger : Theme.border
                clip: true

                // Pause expiration timer while hovered (tracked independently from reply focus)
                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            NotificationService.pauseTimer(toastCard.notifId, "hover");
                        else
                            NotificationService.resumeTimer(toastCard.notifId, "hover");
                    }
                }

                // Background click handler (kept behind content so links/buttons/inputs work directly)
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.LeftButton && toastCard.hasDefault) {
                            NotificationService.invokeDefaultAction(toastCard.entry);
                        } else {
                            NotificationService.dismissPopup(toastCard.entry);
                        }
                    }
                }

                // Urgency left accent stripe
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 3
                    color: toastCard.isCritical
                        ? Theme.danger
                        : (toastCard.isLow ? Theme.textDim : Theme.accent)
                }

                ColumnLayout {
                    id: contentCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 13
                    anchors.rightMargin: 10
                    anchors.topMargin: 10
                    spacing: 6

                    // Header row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        IconImage {
                            visible: toastCard.iconUrl.length > 0 && thumbImg.status !== Image.Ready
                            implicitWidth: 14
                            implicitHeight: 14
                            source: toastCard.iconUrl
                            asynchronous: true
                        }

                        Text {
                            Layout.fillWidth: true
                            text: toastCard.appName
                            elide: Text.ElideRight
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: toastCard.isCritical
                                ? Theme.danger
                                : (toastCard.isLow ? Theme.textMuted : Theme.accent)
                        }

                        Rectangle {
                            visible: toastCard.isCritical
                            implicitWidth: urgentLabel.implicitWidth + 8
                            implicitHeight: 15
                            radius: 3
                            color: Theme.dangerBg
                            border.width: 1
                            border.color: Theme.danger

                            Text {
                                id: urgentLabel
                                anchors.centerIn: parent
                                text: "URGENT"
                                font.family: Theme.fontSans
                                font.pixelSize: 8
                                font.bold: true
                                color: Theme.danger
                            }
                        }

                        Text {
                            text: toastCard.timestamp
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
                                onClicked: NotificationService.dismissPopup(toastCard.entry)
                            }
                        }
                    }

                    // Body + optional thumbnail
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            visible: toastCard.imageUrl.length > 0 && thumbImg.status === Image.Ready
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: 42
                            implicitHeight: 42
                            radius: Theme.radiusSm
                            color: Theme.surfaceAlt
                            border.width: 1
                            border.color: Theme.borderSubtle
                            clip: true

                            Image {
                                id: thumbImg
                                anchors.fill: parent
                                source: toastCard.imageUrl
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                visible: toastCard.summary.length > 0
                                Layout.fillWidth: true
                                text: toastCard.summary
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.text
                            }

                            Text {
                                visible: toastCard.body.length > 0
                                Layout.fillWidth: true
                                text: NotificationService.sanitizeBody(toastCard.body)
                                textFormat: Text.StyledText
                                linkColor: Theme.accent
                                wrapMode: Text.Wrap
                                maximumLineCount: 4
                                elide: Text.ElideRight
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                color: Theme.textMuted
                                onLinkActivated: link => NotificationService.openLink(link)
                            }
                        }
                    }

                    // Progress hint bar (e.g. hints.value in 0..100)
                    Rectangle {
                        visible: toastCard.progress >= 0
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: 2
                        color: Theme.surfaceAlt

                        MouseArea {
                            anchors.fill: parent
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * (Math.max(0, toastCard.progress) / 100.0)
                            radius: 2
                            color: toastCard.isCritical ? Theme.danger : Theme.accent
                        }
                    }

                    // Action buttons (absorb gap clicks so missed clicks don't dismiss toast)
                    Item {
                        visible: toastCard.actionList.length > 0
                        Layout.fillWidth: true
                        implicitHeight: actionFlow.implicitHeight

                        MouseArea {
                            anchors.fill: parent
                        }

                        Flow {
                            id: actionFlow
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: toastCard.actionList

                                delegate: ActionChip {
                                    required property var modelData
                                    text: modelData.text || modelData.identifier
                                    fontSize: 10
                                    padX: 12
                                    chipHeight: 24
                                    onClicked: NotificationService.invokeAction(toastCard.entry, modelData)
                                }
                            }
                        }
                    }

                    // Inline reply input
                    Item {
                        visible: toastCard.canReply
                        Layout.fillWidth: true
                        implicitHeight: replyRow.implicitHeight

                        MouseArea {
                            anchors.fill: parent
                            onClicked: replyInput.forceActiveFocus()
                        }

                        RowLayout {
                            id: replyRow
                            width: parent.width
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: Theme.radiusSm
                                color: Theme.surfaceAlt
                                border.width: 1
                                border.color: replyInput.activeFocus ? Theme.accent : Theme.border

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.IBeamCursor
                                    onClicked: replyInput.forceActiveFocus()
                                }

                                TextInput {
                                    id: replyInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    clip: true
                                    selectByMouse: true

                                    onActiveFocusChanged: {
                                        if (activeFocus)
                                            NotificationService.pauseTimer(toastCard.notifId, "reply");
                                        else
                                            NotificationService.resumeTimer(toastCard.notifId, "reply");
                                    }

                                    Keys.onEscapePressed: focus = false

                                    onAccepted: {
                                        const msg = text;
                                        text = "";
                                        NotificationService.sendReply(toastCard.entry, msg);
                                    }

                                    Text {
                                        visible: replyInput.text.length === 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (toastCard.notif && toastCard.notif.inlineReplyPlaceholder)
                                            ? toastCard.notif.inlineReplyPlaceholder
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
                                chipHeight: 28
                                enabled: replyInput.text.trim().length > 0
                                onClicked: {
                                    const msg = replyInput.text;
                                    replyInput.text = "";
                                    NotificationService.sendReply(toastCard.entry, msg);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

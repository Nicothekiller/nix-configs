import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications

ClippingRectangle {
    id: card

    required property int notifId
    property string mode: "toast" // "toast" | "drawer"
    property bool expanded: false

    readonly property bool isToast: mode === "toast"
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
        (entry && entry.cachedImage && entry.cachedImage.length > 0)
            ? entry.cachedImage
            : (notif ? notif.image : (entry ? entry.image : ""))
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

    implicitHeight: contentCol.implicitHeight + (isToast ? 20 : 16)
    radius: isToast ? Theme.radiusMd : Theme.radiusSm
    color: isToast ? Theme.surface : Theme.surfaceAlt
    border.width: 1
    border.color: isCritical ? Theme.danger : (isToast ? Theme.border : Theme.borderSubtle)

    // Pause toast expiration timer while hovered (tracked independently from reply focus)
    HoverHandler {
        enabled: card.isToast
        onHoveredChanged: {
            if (hovered)
                NotificationService.pauseTimer(card.notifId, "hover");
            else
                NotificationService.resumeTimer(card.notifId, "hover");
        }
    }

    // Background click handler (behind content so links/buttons/inputs work directly)
    MouseArea {
        anchors.fill: parent
        enabled: card.isToast || card.hasDefault
        acceptedButtons: card.isToast ? (Qt.LeftButton | Qt.RightButton | Qt.MiddleButton) : Qt.LeftButton
        cursorShape: (card.isToast || card.hasDefault) ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton && card.hasDefault) {
                NotificationService.invokeDefaultAction(card.entry);
            } else if (card.isToast) {
                NotificationService.dismissPopup(card.entry);
            }
        }
    }

    // Urgency left accent stripe
    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 3
        color: card.isCritical
            ? Theme.danger
            : (card.isLow ? Theme.textDim : Theme.accent)
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: card.isToast ? 12 : 10
        anchors.rightMargin: card.isToast ? 9 : 7
        anchors.topMargin: card.isToast ? 9 : 7
        spacing: card.isToast ? 6 : 5

        // Header row
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            IconImage {
                visible: card.iconUrl.length > 0 && thumbImg.status !== Image.Ready
                implicitWidth: card.isToast ? 14 : 13
                implicitHeight: card.isToast ? 14 : 13
                source: card.iconUrl
                asynchronous: true
            }

            Text {
                Layout.fillWidth: true
                text: card.appName
                elide: Text.ElideRight
                font.family: Theme.fontSans
                font.pixelSize: 10
                font.weight: Font.Medium
                color: card.isCritical
                    ? Theme.danger
                    : (card.isLow ? Theme.textMuted : Theme.accent)
            }

            Rectangle {
                visible: card.isCritical
                implicitWidth: urgentLabel.implicitWidth + 8
                implicitHeight: card.isToast ? 15 : 14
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
                text: card.timestamp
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
                    onClicked: {
                        if (card.isToast)
                            NotificationService.dismissPopup(card.entry);
                        else
                            NotificationService.dismissHistory(card.entry);
                    }
                }
            }
        }

        // Body + optional thumbnail
        RowLayout {
            Layout.fillWidth: true
            spacing: card.isToast ? 10 : 8

            Rectangle {
                visible: card.imageUrl.length > 0 && thumbImg.status === Image.Ready
                Layout.alignment: Qt.AlignTop
                implicitWidth: card.isToast ? 42 : 36
                implicitHeight: card.isToast ? 42 : 36
                radius: Theme.radiusSm
                color: card.isToast ? Theme.surfaceAlt : Theme.surface
                border.width: 1
                border.color: Theme.borderSubtle
                clip: true

                Image {
                    id: thumbImg
                    anchors.fill: parent
                    source: card.imageUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: card.isToast ? 3 : 2

                Text {
                    visible: card.summary.length > 0
                    Layout.fillWidth: true
                    text: card.summary
                    wrapMode: Text.Wrap
                    maximumLineCount: card.isToast ? 2 : 10
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    id: bodyText
                    visible: card.body.length > 0
                    Layout.fillWidth: true
                    text: NotificationService.sanitizeBody(card.body)
                    textFormat: Text.StyledText
                    linkColor: Theme.accent
                    wrapMode: Text.Wrap
                    maximumLineCount: card.isToast ? 4 : (card.expanded ? 100 : 5)
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.textMuted
                    onLinkActivated: link => NotificationService.openLink(link)
                }

                Text {
                    visible: !card.isToast && (bodyText.truncated || card.expanded)
                    text: card.expanded ? "Show less" : "Show more"
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    color: expandArea.containsMouse ? Theme.text : Theme.accent

                    MouseArea {
                        id: expandArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.expanded = !card.expanded
                    }
                }
            }
        }

        // Progress hint bar (e.g. hints.value in 0..100)
        Rectangle {
            visible: card.progress >= 0
            Layout.fillWidth: true
            implicitHeight: 4
            radius: 2
            color: card.isToast ? Theme.surfaceAlt : Theme.surface

            MouseArea {
                anchors.fill: parent
            }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * (Math.max(0, card.progress) / 100.0)
                radius: 2
                color: card.isCritical ? Theme.danger : Theme.accent
            }
        }

        // Action buttons (absorb gap clicks so missed clicks don't dismiss toast)
        Item {
            visible: card.actionList.length > 0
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
                    model: card.actionList

                    delegate: ActionChip {
                        required property var modelData
                        text: modelData.text || modelData.identifier
                        fontSize: 10
                        padX: card.isToast ? 12 : 10
                        chipHeight: card.isToast ? 24 : 22
                        onClicked: NotificationService.invokeAction(card.entry, modelData)
                    }
                }
            }
        }

        // Inline reply input
        Item {
            visible: card.canReply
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
                    implicitHeight: card.isToast ? 28 : 26
                    radius: Theme.radiusSm
                    color: card.isToast ? Theme.surfaceAlt : Theme.surface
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
                            if (!card.isToast)
                                return;
                            if (activeFocus)
                                NotificationService.pauseTimer(card.notifId, "reply");
                            else
                                NotificationService.resumeTimer(card.notifId, "reply");
                        }

                        Keys.onEscapePressed: event => {
                            if (card.isToast) {
                                focus = false;
                                event.accepted = true;
                            } else {
                                event.accepted = false;
                            }
                        }

                        onAccepted: {
                            const msg = text;
                            text = "";
                            NotificationService.sendReply(card.entry, msg);
                        }

                        Text {
                            visible: replyInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: (card.notif && card.notif.inlineReplyPlaceholder)
                                ? card.notif.inlineReplyPlaceholder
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
                    chipHeight: card.isToast ? 28 : 26
                    enabled: replyInput.text.trim().length > 0
                    onClicked: {
                        const msg = replyInput.text;
                        replyInput.text = "";
                        NotificationService.sendReply(card.entry, msg);
                    }
                }
            }
        }
    }
}

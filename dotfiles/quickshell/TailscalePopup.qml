import QtQuick
import QtQuick.Layouts

ShellPopup {
    popupId: "tailscale"
    placement: "right"
    cardWidth: 320
    maxCardHeight: 460

    Component.onCompleted: TailscaleService.refresh()

    ColumnLayout {
        width: parent.width
        spacing: 10

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: "Tailscale"
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    visible: TailscaleService.tailnetName.length > 0
                    Layout.fillWidth: true
                    text: TailscaleService.tailnetName
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    color: Theme.textMuted
                }
            }

            ActionChip {
                text: TailscaleService.busy
                    ? "Working..."
                    : (TailscaleService.connected ? "Connected" : "Off")
                fontSize: 10
                chipHeight: 24
                active: TailscaleService.connected
                mutedText: !TailscaleService.connected
                enabled: !TailscaleService.busy
                onClicked: TailscaleService.toggle()
            }
        }

        // Error banner (command errors or daemon unreachable)
        Rectangle {
            visible: TailscaleService.activeError.length > 0
            Layout.fillWidth: true
            implicitHeight: errRow.implicitHeight + 14
            radius: Theme.radiusSm
            color: Theme.dangerBg
            border.width: 1
            border.color: Theme.danger

            RowLayout {
                id: errRow
                anchors.fill: parent
                anchors.margins: 7
                spacing: 8

                Text {
                    text: "󰀪"
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    color: Theme.danger
                    Layout.alignment: Qt.AlignTop
                }

                Text {
                    Layout.fillWidth: true
                    text: TailscaleService.activeError
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.text
                }

                ActionChip {
                    visible: TailscaleService.lastError.length > 0
                    text: "✕"
                    variant: "ghost"
                    fontSize: 10
                    padX: 6
                    chipHeight: 20
                    mutedText: true
                    Layout.alignment: Qt.AlignTop
                    onClicked: TailscaleService.clearError()
                }
            }
        }

        // NeedsLogin banner
        Rectangle {
            visible: TailscaleService.backendState === "NeedsLogin"
            Layout.fillWidth: true
            implicitHeight: loginRow.implicitHeight + 14
            radius: Theme.radiusSm
            color: Theme.surfaceAlt
            border.width: 1
            border.color: Theme.warn

            RowLayout {
                id: loginRow
                anchors.fill: parent
                anchors.margins: 7
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "Authentication required"
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.warn
                }

                ActionChip {
                    visible: TailscaleService.authUrl.length > 0
                    text: "Sign in"
                    variant: "primary"
                    fontSize: 10
                    chipHeight: 22
                    onClicked: TailscaleService.openAuthUrl()
                }
            }
        }

        // Health warnings from tailscaled
        Rectangle {
            visible: TailscaleService.connected && TailscaleService.healthWarnings.length > 0
            Layout.fillWidth: true
            implicitHeight: healthText.implicitHeight + 12
            radius: Theme.radiusSm
            color: Theme.surfaceAlt
            border.width: 1
            border.color: Theme.warn

            Text {
                id: healthText
                anchors.fill: parent
                anchors.margins: 6
                text: TailscaleService.healthWarnings.join("\n")
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.family: Theme.fontSans
                font.pixelSize: 10
                color: Theme.warn
            }
        }

        // Self device card (left-click copies IP, right-click copies DNS name)
        Rectangle {
            visible: TailscaleService.selfNode !== null
            Layout.fillWidth: true
            implicitHeight: 46
            radius: Theme.radiusSm
            color: selfArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
            border.width: 1
            border.color: Theme.borderSubtle

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: "󰖂"
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    color: TailscaleService.connected ? Theme.ok : Theme.textDim
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: TailscaleService.selfNode ? TailscaleService.selfNode.hostName : ""
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.text
                    }

                    Text {
                        Layout.fillWidth: true
                        text: TailscaleService.selfNode && TailscaleService.selfNode.ipv4
                            ? (TailscaleService.selfNode.ipv4 + "  •  This device")
                            : TailscaleService.backendState
                        elide: Text.ElideRight
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textMuted
                    }
                }

                Text {
                    visible: TailscaleService.selfNode !== null && TailscaleService.selfNode.ipv4.length > 0
                    text: "󰅍"
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: selfArea.containsMouse ? Theme.accent : Theme.textDim
                }
            }

            MouseArea {
                id: selfArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => TailscaleService.copyNode(
                    TailscaleService.selfNode,
                    mouse.button === Qt.RightButton
                )
            }
        }

        // Peers section header
        RowLayout {
            visible: TailscaleService.totalCount > 0
            Layout.fillWidth: true

            Text {
                text: "Devices (" + TailscaleService.onlineCount + "/" + TailscaleService.totalCount + " online)"
                font.family: Theme.fontSans
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Theme.textMuted
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "L: IP  R: DNS"
                font.family: Theme.fontSans
                font.pixelSize: 10
                color: Theme.textDim
            }
        }

        // Peers list
        ListView {
            visible: TailscaleService.totalCount > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(180, Math.max(0, TailscaleService.totalCount * 36 - 4))
            clip: true
            spacing: 4
            model: TailscaleService.peers

            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width
                height: 32
                radius: Theme.radiusSm
                color: peerArea.containsMouse ? Theme.surfaceHover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    Rectangle {
                        width: 7
                        height: 7
                        radius: 4
                        color: modelData.online ? Theme.ok : Theme.textDim
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.hostName
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: modelData.online ? Theme.text : Theme.textDim
                    }

                    Text {
                        visible: modelData.ipv4.length > 0
                        text: modelData.ipv4
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: peerArea.containsMouse ? Theme.accent : (modelData.online ? Theme.textMuted : Theme.textDim)
                    }
                }

                MouseArea {
                    id: peerArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => TailscaleService.copyNode(
                        modelData,
                        mouse.button === Qt.RightButton
                    )
                }
            }
        }

        // Empty state
        Text {
            visible: TailscaleService.available && TailscaleService.totalCount === 0
            Layout.fillWidth: true
            text: TailscaleService.connected ? "No other devices on tailnet" : "Tailscale is disconnected"
            horizontalAlignment: Text.AlignHCenter
            font.family: Theme.fontSans
            font.pixelSize: 11
            color: Theme.textDim
            topPadding: 4
            bottomPadding: 4
        }

        // Footer
        ActionChip {
            Layout.fillWidth: true
            text: "Refresh"
            mutedText: true
            onClicked: TailscaleService.refresh()
        }
    }
}

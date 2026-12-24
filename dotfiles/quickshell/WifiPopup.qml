import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: ShellState.activePopup === "wifi"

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
            width: 310
            implicitHeight: Math.min(390, contentCol.implicitHeight + 24)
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
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Network"
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.text
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: toggleLabel.implicitWidth + 14
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: NetworkService.wifiEnabled ? Theme.accentBg : Theme.surfaceAlt
                        border.width: 1
                        border.color: NetworkService.wifiEnabled ? Theme.accent : Theme.border

                        Text {
                            id: toggleLabel
                            anchors.centerIn: parent
                            text: NetworkService.wifiEnabled ? "Wi-Fi On" : "Wi-Fi Off"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: NetworkService.wifiEnabled ? Theme.accent : Theme.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkService.toggleWifi()
                        }
                    }
                }

                // Current status card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: Theme.radiusSm
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: NetworkService.connectionType === "ethernet"
                                ? "󰈀"
                                : (NetworkService.connected ? "󰤨" : "󰤮")
                            font.family: Theme.fontMono
                            font.pixelSize: 16
                            color: NetworkService.connected ? Theme.ok : Theme.textDim
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: NetworkService.connected
                                    ? (NetworkService.ssid || (NetworkService.connectionType === "ethernet" ? "Wired Ethernet" : "Connected"))
                                    : "Disconnected"
                                elide: Text.ElideRight
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Theme.text
                            }

                            Text {
                                text: NetworkService.connected
                                    ? (NetworkService.connectionType === "ethernet" ? "Ethernet" : ("Wi-Fi • " + NetworkService.signal + "%"))
                                    : (NetworkService.wifiEnabled ? "No active connection" : "Wi-Fi disabled")
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }
                    }
                }

                // Scanned Wi-Fi list
                ListView {
                    visible: NetworkService.wifiEnabled && NetworkService.networks.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(180, NetworkService.networks.length * 36)
                    clip: true
                    spacing: 4
                    model: NetworkService.networks

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 32
                        radius: Theme.radiusSm
                        color: modelData.active
                            ? Theme.accentBg
                            : (netItemArea.containsMouse ? Theme.surfaceHover : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: modelData.signal >= 75 ? "󰤨" : (modelData.signal >= 50 ? "󰤥" : (modelData.signal >= 25 ? "󰤢" : "󰤟"))
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                color: modelData.active ? Theme.accent : Theme.textMuted
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.ssid
                                elide: Text.ElideRight
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                color: Theme.text
                            }

                            Text {
                                visible: modelData.secure
                                text: "󰌾"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: Theme.textDim
                            }
                        }

                        MouseArea {
                            id: netItemArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!modelData.active) NetworkService.connectTo(modelData.ssid)
                        }
                    }
                }

                // Footer actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSm
                        color: scanArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: NetworkService.scanning ? "Scanning..." : "Refresh"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }

                        MouseArea {
                            id: scanArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                NetworkService.refresh();
                                NetworkService.scanNetworks();
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSm
                        color: editorArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Settings"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.text
                        }

                        MouseArea {
                            id: editorArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkService.openEditor()
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

ShellPopup {
    id: root

    popupId: "tray"
    placement: "right"
    cardWidth: 280
    maxCardHeight: 440
    handleEscape: false

    Component.onCompleted: trayRoot.forceActiveFocus()

    Item {
        id: trayRoot
        width: parent.width
        implicitHeight: contentCol.implicitHeight
        focus: true

        Keys.onEscapePressed: {
            if (TrayService.currentMenu !== null)
                TrayService.popMenu();
            else
                ShellState.closeAll();
        }

        ColumnLayout {
            id: contentCol
            width: parent.width
            spacing: 8

            // === HEADER ===
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                ActionChip {
                    visible: TrayService.currentMenu !== null
                    text: "󰁍"
                    mono: true
                    fontSize: 13
                    chipHeight: 24
                    implicitWidth: 24
                    onClicked: TrayService.popMenu()
                }

                Text {
                    Layout.fillWidth: true
                    text: TrayService.currentMenu !== null
                        ? TrayService.currentMenu.title
                        : "System Tray"
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    visible: TrayService.currentMenu === null
                    text: SystemTray.items.values.length + ""
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.textDim
                }
            }

            // === TRAY ITEMS LIST (default view) ===
            ColumnLayout {
                visible: TrayService.currentMenu === null
                Layout.fillWidth: true
                spacing: 4

                Text {
                    visible: SystemTray.items.values.length === 0
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    Layout.bottomMargin: 8
                    text: "No tray icons"
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    color: Theme.textDim
                }

                Repeater {
                    model: SystemTray.items

                    delegate: Rectangle {
                        id: itemRow
                        required property SystemTrayItem modelData
                        readonly property bool pinned: TrayService.isPinned(modelData)

                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: Theme.radiusSm
                        color: rowArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: pinned ? Theme.accentBg : Theme.borderSubtle

                        MouseArea {
                            id: rowArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    TrayService.activateItem(modelData, true, false);
                                } else if (mouse.button === Qt.MiddleButton) {
                                    modelData.secondaryActivate();
                                    ShellState.closeAll();
                                } else {
                                    TrayService.activateItem(modelData, false, false);
                                }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 8

                            IconImage {
                                implicitWidth: 18
                                implicitHeight: 18
                                source: modelData.icon
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.title || modelData.tooltipTitle || modelData.id || "App"
                                elide: Text.ElideRight
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                color: Theme.text
                            }

                            // Explicit menu button (always opens DBus menu)
                            Rectangle {
                                visible: modelData.hasMenu
                                implicitWidth: 24
                                implicitHeight: 24
                                radius: Theme.radiusSm
                                color: menuBtnArea.containsMouse ? Theme.surface : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰍜"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
                                    color: menuBtnArea.containsMouse ? Theme.accent : Theme.textMuted
                                }

                                MouseArea {
                                    id: menuBtnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: TrayService.openItemMenu(modelData, false)
                                }
                            }

                            // Pin to bar toggle
                            Rectangle {
                                implicitWidth: 24
                                implicitHeight: 24
                                radius: Theme.radiusSm
                                color: itemRow.pinned
                                    ? Theme.accentBg
                                    : (pinBtnArea.containsMouse ? Theme.surface : "transparent")

                                Text {
                                    anchors.centerIn: parent
                                    text: itemRow.pinned ? "󰐃" : "󰤱"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    color: itemRow.pinned ? Theme.accent : Theme.textDim
                                }

                                MouseArea {
                                    id: pinBtnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: TrayService.togglePin(modelData)
                                }
                            }
                        }
                    }
                }
            }

            // === DBUS MENU VIEW (via QsMenuOpener) ===
            Flickable {
                id: menuFlickable
                visible: TrayService.currentMenu !== null
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(360, menuCol.implicitHeight)
                contentHeight: menuCol.implicitHeight
                clip: true

                Connections {
                    target: TrayService
                    function onCurrentMenuChanged() {
                        menuFlickable.contentY = 0;
                    }
                }

                ColumnLayout {
                    id: menuCol
                    width: parent.width
                    spacing: 3

                    Repeater {
                        model: TrayService.currentMenu && TrayService.currentMenu.opener
                            ? TrayService.currentMenu.opener.children
                            : null

                        delegate: Item {
                            required property QsMenuEntry modelData

                            Layout.fillWidth: true
                            implicitHeight: modelData.isSeparator ? 9 : 32

                            // Separator
                            Rectangle {
                                visible: modelData.isSeparator
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                height: 1
                                color: Theme.border
                            }

                            // Action / Submenu row
                            Rectangle {
                                visible: !modelData.isSeparator
                                anchors.fill: parent
                                radius: Theme.radiusSm
                                color: (modelData.enabled && entryArea.containsMouse)
                                    ? Theme.surfaceHover
                                    : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    IconImage {
                                        visible: modelData.icon && modelData.icon.length > 0
                                        implicitWidth: 14
                                        implicitHeight: 14
                                        source: modelData.icon || ""
                                    }

                                    Text {
                                        visible: modelData.buttonType !== QsMenuButtonType.None
                                        text: modelData.checkState === Qt.Checked ? "󰄬" : " "
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        color: Theme.accent
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.text || ""
                                        elide: Text.ElideRight
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        color: modelData.enabled ? Theme.text : Theme.textDim
                                    }

                                    Text {
                                        visible: modelData.hasChildren
                                        text: "󰅂"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 13
                                        color: Theme.textMuted
                                    }
                                }

                                MouseArea {
                                    id: entryArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: modelData.enabled
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.hasChildren) {
                                            TrayService.pushSubmenu(modelData.text, modelData);
                                        } else {
                                            modelData.triggered();
                                            ShellState.closeAll();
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
}

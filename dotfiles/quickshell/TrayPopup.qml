import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Widgets

PanelWindow {
    id: root

    visible: ShellState.activePopup === "tray"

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

    QsMenuOpener {
        id: menuOpener
        menu: TrayService.currentMenu ? TrayService.currentMenu.handle : null
    }

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: {
            if (TrayService.currentMenu !== null) {
                TrayService.popMenu();
            } else {
                ShellState.closeAll();
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Rectangle {
            width: 280
            implicitHeight: Math.min(440, contentCol.implicitHeight + 24)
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
                spacing: 8

                // === HEADER ===
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        visible: TrayService.currentMenu !== null
                        implicitWidth: 24
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: backArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt

                        Text {
                            anchors.centerIn: parent
                            text: "󰁍"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: Theme.text
                        }

                        MouseArea {
                            id: backArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: TrayService.popMenu()
                        }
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
                        font.family: Theme.fontMono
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
                    visible: TrayService.currentMenu !== null
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(360, menuCol.implicitHeight)
                    contentHeight: menuCol.implicitHeight
                    clip: true

                    ColumnLayout {
                        id: menuCol
                        width: parent.width
                        spacing: 3

                        Repeater {
                            model: menuOpener.children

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
}

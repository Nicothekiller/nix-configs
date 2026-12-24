import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: ShellState.activePopup === "clipboard"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-popup"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    property string query: ""

    readonly property var filteredEntries: {
        const q = query.trim().toLowerCase();
        const all = ClipboardService.entries;
        if (!q)
            return all;
        const out = [];
        for (let i = 0; i < all.length; i++) {
            if (all[i].preview.toLowerCase().indexOf(q) !== -1)
                out.push(all[i]);
        }
        return out;
    }

    onVisibleChanged: {
        if (visible) {
            query = "";
            searchInput.text = "";
            ClipboardService.refresh();
            searchInput.forceActiveFocus();
        }
    }

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: ShellState.closeAll()

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Rectangle {
            width: 360
            implicitHeight: Math.min(460, clipCol.implicitHeight + 24)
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
                id: clipCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 10

                // Header
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Clipboard"
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.text
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: root.filteredEntries.length + " items"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textDim
                    }

                    Rectangle {
                        visible: ClipboardService.entries.length > 0
                        implicitWidth: clearLabel.implicitWidth + 12
                        implicitHeight: 22
                        radius: Theme.radiusSm
                        color: clearArea.containsMouse ? Theme.dangerBg : Theme.surfaceAlt
                        border.width: 1
                        border.color: clearArea.containsMouse ? Theme.danger : Theme.border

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
                            onClicked: ClipboardService.wipe()
                        }
                    }
                }

                // Search input
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: Theme.radiusSm
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.accent : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: "󰍉"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: Theme.textMuted
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            onTextChanged: root.query = text
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            selectByMouse: true
                            clip: true

                            Keys.onEscapePressed: ShellState.closeAll()
                            Keys.onReturnPressed: {
                                if (root.filteredEntries.length > 0) {
                                    ClipboardService.copyEntry(root.filteredEntries[0].id);
                                    ShellState.closeAll();
                                }
                            }

                            Text {
                                visible: searchInput.text.length === 0
                                text: "Filter clipboard..."
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }

                // Empty state
                Rectangle {
                    visible: root.filteredEntries.length === 0
                    Layout.fillWidth: true
                    implicitHeight: 56
                    radius: Theme.radiusSm
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: ClipboardService.loading
                            ? "Loading history..."
                            : (root.query ? "No matching entries" : "Clipboard history is empty")
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Entries list
                ListView {
                    visible: root.filteredEntries.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(340, root.filteredEntries.length * 42)
                    clip: true
                    spacing: 4
                    model: root.filteredEntries

                    delegate: Rectangle {
                        id: itemRect
                        required property var modelData
                        width: ListView.view.width
                        height: 38
                        radius: Theme.radiusSm
                        color: itemArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: itemArea.containsMouse ? Theme.border : Theme.borderSubtle

                        MouseArea {
                            id: itemArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ClipboardService.copyEntry(modelData.id);
                                ShellState.closeAll();
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: modelData.isImage ? "󰋩" : "󰅍"
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                color: modelData.isImage ? Theme.accent : Theme.textDim
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.preview
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                font.family: modelData.isImage ? Theme.fontMono : Theme.fontSans
                                font.pixelSize: 11
                                color: modelData.isImage ? Theme.textMuted : Theme.text
                            }

                            Rectangle {
                                implicitWidth: 22
                                implicitHeight: 22
                                radius: Theme.radiusSm
                                color: delArea.containsMouse ? Theme.dangerBg : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    color: delArea.containsMouse ? Theme.danger : Theme.textDim
                                }

                                MouseArea {
                                    id: delArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ClipboardService.deleteEntry(modelData.raw)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

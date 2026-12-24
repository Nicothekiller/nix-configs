import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: ShellState.activePopup === "clipboard"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-clipboard"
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
    property int selectedIndex: 0
    property bool keyboardNav: true
    property real lastPointerX: -1
    property real lastPointerY: -1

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

    onFilteredEntriesChanged: {
        if (filteredEntries.length === 0) {
            selectedIndex = 0;
        } else if (selectedIndex >= filteredEntries.length) {
            selectedIndex = filteredEntries.length - 1;
        }
    }

    Component.onCompleted: {
        ClipboardService.refresh();
        searchInput.forceActiveFocus();
    }

    onVisibleChanged: {
        if (visible) {
            query = "";
            selectedIndex = 0;
            keyboardNav = true;
            lastPointerX = -1;
            lastPointerY = -1;
            searchInput.text = "";
            ClipboardService.refresh();
            searchInput.forceActiveFocus();
        }
    }

    function copySelected() {
        if (filteredEntries.length > 0 && selectedIndex >= 0 && selectedIndex < filteredEntries.length) {
            ClipboardService.copyEntry(filteredEntries[selectedIndex].id);
            ShellState.closeAll();
        }
    }

    function deleteSelected() {
        if (filteredEntries.length > 0 && selectedIndex >= 0 && selectedIndex < filteredEntries.length) {
            ClipboardService.deleteEntry(filteredEntries[selectedIndex].raw);
        }
    }

    // Backdrop click to dismiss
    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: "#66000000"

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }
    }

    // Centered modal card
    Rectangle {
        width: 520
        height: 460
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 90
        radius: Theme.radiusLg
        color: Theme.surface
        border.width: 1
        border.color: Theme.border

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Search bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: Theme.radiusMd
                color: Theme.surfaceAlt
                border.width: 1
                border.color: searchInput.activeFocus ? Theme.accent : Theme.border

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: "󰅍"
                        font.family: Theme.fontMono
                        font.pixelSize: 15
                        color: Theme.accent
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.text
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        clip: true
                        selectByMouse: true

                        onTextChanged: {
                            root.query = text;
                            root.selectedIndex = 0;
                            root.keyboardNav = true;
                        }

                        Keys.onEscapePressed: ShellState.closeAll()
                        Keys.onReturnPressed: root.copySelected()
                        Keys.onEnterPressed: root.copySelected()
                        Keys.onDeletePressed: event => {
                            if (event.modifiers & Qt.ShiftModifier) {
                                root.deleteSelected();
                                event.accepted = true;
                            }
                        }
                        Keys.onDownPressed: {
                            if (root.filteredEntries.length > 0) {
                                root.keyboardNav = true;
                                root.selectedIndex = Math.min(root.filteredEntries.length - 1, root.selectedIndex + 1);
                                clipList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onUpPressed: {
                            if (root.filteredEntries.length > 0) {
                                root.keyboardNav = true;
                                root.selectedIndex = Math.max(0, root.selectedIndex - 1);
                                clipList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                            }
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Search clipboard history..."
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: 13
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        visible: root.filteredEntries.length > 0
                        text: root.filteredEntries.length
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: Theme.textDim
                    }

                    Rectangle {
                        visible: ClipboardService.entries.length > 0
                        implicitWidth: clearLabel.implicitWidth + 12
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: clearArea.containsMouse ? Theme.dangerBg : Theme.bgSolid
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
            }

            // Empty state
            Item {
                visible: root.filteredEntries.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true

                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰅍"
                        font.family: Theme.fontMono
                        font.pixelSize: 28
                        color: Theme.textDim
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: ClipboardService.loading
                            ? "Loading clipboard history..."
                            : (root.query ? "No matching entries" : "Clipboard history is empty")
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: Theme.textMuted
                    }
                }
            }

            // Results list
            ListView {
                id: clipList
                visible: root.filteredEntries.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: root.filteredEntries

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    width: clipList.width
                    height: 46
                    radius: Theme.radiusSm
                    color: index === root.selectedIndex
                        ? Theme.accentBg
                        : (!root.keyboardNav && itemArea.containsMouse ? Theme.surfaceHover : "transparent")
                    border.width: index === root.selectedIndex ? 1 : 0
                    border.color: Theme.accent

                    MouseArea {
                        id: itemArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: mouse => {
                            const pt = itemArea.mapToItem(backdrop, mouse.x, mouse.y);
                            if (root.lastPointerX < 0) {
                                root.lastPointerX = pt.x;
                                root.lastPointerY = pt.y;
                                return;
                            }
                            if (Math.abs(pt.x - root.lastPointerX) > 2 || Math.abs(pt.y - root.lastPointerY) > 2) {
                                root.lastPointerX = pt.x;
                                root.lastPointerY = pt.y;
                                root.keyboardNav = false;
                                root.selectedIndex = index;
                            }
                        }
                        onClicked: {
                            ClipboardService.copyEntry(modelData.id);
                            ShellState.closeAll();
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 10

                        Rectangle {
                            implicitWidth: 26
                            implicitHeight: 26
                            radius: Theme.radiusSm
                            color: modelData.isImage ? Theme.accentBg : Theme.surfaceAlt

                            Text {
                                anchors.centerIn: parent
                                text: modelData.isImage ? "󰋩" : "󰈚"
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                color: modelData.isImage ? Theme.accent : Theme.textMuted
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.preview
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.WrapAnywhere
                            font.family: modelData.isImage ? Theme.fontMono : Theme.fontSans
                            font.pixelSize: 12
                            color: modelData.isImage ? Theme.textMuted : Theme.text
                        }

                        Rectangle {
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: Theme.radiusSm
                            color: delArea.containsMouse ? Theme.dangerBg : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                font.family: Theme.fontMono
                                font.pixelSize: 12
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

            // Footer hints
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "↵ Copy"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textDim
                }

                Text {
                    text: "↑↓ Navigate"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textDim
                }

                Text {
                    text: "⇧Del Remove"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textDim
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Esc Close"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textDim
                }
            }
        }
    }
}

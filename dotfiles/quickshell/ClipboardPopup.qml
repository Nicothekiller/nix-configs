import QtQuick
import QtQuick.Layouts

SearchModalPopup {
    id: root

    popupId: "clipboard"
    cardWidth: 520
    cardHeight: 460
    layerNamespace: "quickshell-clipboard"
    searchIcon: "󰅍"
    searchIconColor: Theme.accent
    placeholder: "Search clipboard history..."
    handleShiftDelete: true
    items: filteredEntries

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

    Component.onCompleted: ClipboardService.refresh()

    onAccepted: entry => {
        ClipboardService.copyEntry(entry.id);
        ShellState.closeAll();
    }

    onShiftDeletePressed: entry => ClipboardService.deleteEntry(entry.raw)

    searchTrailing: [
        Text {
            visible: root.filteredEntries.length > 0
            text: root.filteredEntries.length
            font.family: Theme.fontSans
            font.pixelSize: 11
            color: Theme.textDim
        },
        ActionChip {
            visible: ClipboardService.entries.length > 0
            text: "Clear"
            fontSize: 10
            padX: 12
            chipHeight: 24
            variant: "danger"
            onClicked: ClipboardService.wipe()
        }
    ]

    emptyDelegate: Item {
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

    itemDelegate: Rectangle {
        required property var modelData
        required property int index

        width: root.listView.width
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
            onPositionChanged: mouse => root.trackPointerHover(itemArea, mouse.x, mouse.y, index)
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
                font.family: Theme.fontSans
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

    footer: [
        Text {
            text: "↵ Copy"
            font.family: Theme.fontSans
            font.pixelSize: 10
            color: Theme.textDim
        },
        Text {
            text: "↑↓ Navigate"
            font.family: Theme.fontSans
            font.pixelSize: 10
            color: Theme.textDim
        },
        Text {
            text: "⇧Del Remove"
            font.family: Theme.fontSans
            font.pixelSize: 10
            color: Theme.textDim
        },
        Item { Layout.fillWidth: true },
        Text {
            text: "Esc Close"
            font.family: Theme.fontSans
            font.pixelSize: 10
            color: Theme.textDim
        }
    ]
}

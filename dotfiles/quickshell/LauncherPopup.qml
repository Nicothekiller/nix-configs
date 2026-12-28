import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

SearchModalPopup {
    id: root

    popupId: "launcher"
    cardWidth: 480
    cardHeight: 440
    layerNamespace: "quickshell-launcher"
    searchIcon: "󰍉"
    searchIconColor: Theme.textMuted
    placeholder: "Search applications..."
    items: filteredApps

    // Pre-sort & pre-normalize once when DesktopEntries changes, not on every keystroke.
    readonly property var sortedApps: {
        const all = DesktopEntries.applications.values;
        const list = [];
        for (let i = 0; i < all.length; i++) {
            const app = all[i];
            if (!app || app.noDisplay)
                continue;
            list.push({
                app: app,
                search: ((app.name || "") + " " + (app.genericName || "") + " " + (app.comment || "")).toLowerCase()
            });
        }
        list.sort((a, b) => (a.app.name || "").localeCompare(b.app.name || ""));
        return list;
    }

    readonly property var filteredApps: {
        const q = query.trim().toLowerCase();
        const result = [];
        for (let i = 0; i < sortedApps.length && result.length < 40; i++) {
            if (q === "" || sortedApps[i].search.indexOf(q) !== -1)
                result.push(sortedApps[i].app);
        }
        return result;
    }

    onAccepted: app => {
        app.execute();
        ShellState.closeAll();
    }

    itemDelegate: Rectangle {
        required property var modelData
        required property int index

        width: root.listView.width
        height: 44
        radius: Theme.radiusSm
        color: index === root.selectedIndex
            ? Theme.accentBg
            : (!root.keyboardNav && itemArea.containsMouse ? Theme.surfaceHover : "transparent")
        border.width: index === root.selectedIndex ? 1 : 0
        border.color: Theme.accent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            IconImage {
                implicitWidth: 24
                implicitHeight: 24
                source: Quickshell.iconPath(modelData.icon || "application-x-executable", true)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: modelData.name || ""
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    color: Theme.text
                }

                Text {
                    visible: (modelData.comment || modelData.genericName || "").length > 0
                    Layout.fillWidth: true
                    text: modelData.comment || modelData.genericName || ""
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.textMuted
                }
            }
        }

        MouseArea {
            id: itemArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: mouse => root.trackPointerHover(itemArea, mouse.x, mouse.y, index)
            onClicked: {
                modelData.execute();
                ShellState.closeAll();
            }
        }
    }
}

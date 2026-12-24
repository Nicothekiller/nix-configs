import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

ShellPopup {
    id: root

    popupId: "launcher"
    placement: "top-modal"
    cardWidth: 480
    cardHeight: 440
    cardPadding: 14
    dimBackdrop: true
    exclusiveFocus: true
    layerNamespace: "quickshell-launcher"
    handleEscape: false

    property string query: ""
    property int selectedIndex: 0
    property bool keyboardNav: true
    property real lastPointerX: -1
    property real lastPointerY: -1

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

    Component.onCompleted: searchInput.forceActiveFocus()

    function launchSelected() {
        if (filteredApps.length > 0 && selectedIndex >= 0 && selectedIndex < filteredApps.length) {
            filteredApps[selectedIndex].execute();
            ShellState.closeAll();
        }
    }

    ColumnLayout {
        anchors.fill: parent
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
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: "󰍉"
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                    color: Theme.textMuted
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
                    Keys.onReturnPressed: root.launchSelected()
                    Keys.onEnterPressed: root.launchSelected()
                    Keys.onDownPressed: {
                        if (root.filteredApps.length > 0) {
                            root.keyboardNav = true;
                            root.selectedIndex = Math.min(root.filteredApps.length - 1, root.selectedIndex + 1);
                            appList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                        }
                    }
                    Keys.onUpPressed: {
                        if (root.filteredApps.length > 0) {
                            root.keyboardNav = true;
                            root.selectedIndex = Math.max(0, root.selectedIndex - 1);
                            appList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                        }
                    }

                    Text {
                        visible: searchInput.text.length === 0
                        text: "Search applications..."
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        // Results list
        ListView {
            id: appList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: root.filteredApps

            delegate: Rectangle {
                required property var modelData
                required property int index

                width: appList.width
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
                    onPositionChanged: mouse => {
                        const pt = itemArea.mapToItem(root.card, mouse.x, mouse.y);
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
                        modelData.execute();
                        ShellState.closeAll();
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: root

    visible: ShellState.activePopup === "launcher"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"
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

    readonly property var filteredApps: {
        const q = query.trim().toLowerCase();
        const all = DesktopEntries.applications.values;
        const result = [];
        for (let i = 0; i < all.length; i++) {
            const app = all[i];
            if (!app || app.noDisplay)
                continue;
            const name = (app.name || "").toLowerCase();
            const generic = (app.genericName || "").toLowerCase();
            const comment = (app.comment || "").toLowerCase();
            if (q === "" || name.indexOf(q) !== -1 || generic.indexOf(q) !== -1 || comment.indexOf(q) !== -1) {
                result.push(app);
            }
        }
        result.sort((a, b) => (a.name || "").localeCompare(b.name || ""));
        return result.slice(0, 40);
    }

    Component.onCompleted: searchInput.forceActiveFocus()

    onVisibleChanged: {
        if (visible) {
            query = "";
            selectedIndex = 0;
            keyboardNav = true;
            lastPointerX = -1;
            lastPointerY = -1;
            searchInput.text = "";
            searchInput.forceActiveFocus();
        }
    }

    function launchSelected() {
        if (filteredApps.length > 0 && selectedIndex >= 0 && selectedIndex < filteredApps.length) {
            filteredApps[selectedIndex].execute();
            ShellState.closeAll();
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
        width: 480
        height: 440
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
                            modelData.execute();
                            ShellState.closeAll();
                        }
                    }
                }
            }
        }
    }
}

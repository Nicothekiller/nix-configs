import QtQuick
import QtQuick.Layouts

Item {
    id: wsTab

    // Workspace drag-and-drop state
    property int dragWsId: -1
    property string dragWsName: ""
    property string dragWsSourceMon: ""
    property string dragWsHoverMon: ""
    property real dragWsX: 0
    property real dragWsY: 0

    onVisibleChanged: {
        if (!visible)
            clearWsDrag();
    }

    function clearWsDrag() {
        dragWsId = -1;
        dragWsName = "";
        dragWsSourceMon = "";
        dragWsHoverMon = "";
    }

    function findMonitorColumnAt(tabX, tabY) {
        const kids = wsRow.children;
        for (let i = 0; i < kids.length; i++) {
            const col = kids[i];
            if (!col || typeof col.monName !== "string" || col.monName.length === 0)
                continue;
            const pt = wsTab.mapToItem(col, tabX, tabY);
            if (pt.x >= 0 && pt.x <= col.width && pt.y >= 0 && pt.y <= col.height)
                return col.monName;
        }
        return "";
    }

    Flickable {
        anchors.fill: parent
        contentHeight: wsRow.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        RowLayout {
            id: wsRow
            width: parent.width
            spacing: 10

            Repeater {
                model: MonitorService.monitors.filter(m => !m.disabled)

                delegate: Rectangle {
                    id: wsColCard
                    required property var modelData
                    readonly property string monName: modelData.name
                    readonly property var monWorkspaces: MonitorService.workspaces.filter(w => w.monitor === monName)
                    readonly property var otherMonitors: MonitorService.monitors
                        .filter(m => !m.disabled && m.name !== monName)
                        .map(m => m.name)
                    readonly property bool isDropTarget: wsTab.dragWsId >= 0
                        && wsTab.dragWsHoverMon === monName
                        && wsTab.dragWsSourceMon !== monName

                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: wsColInner.implicitHeight + 20
                    radius: Theme.radiusMd
                    color: isDropTarget ? Theme.accentBg : Theme.surfaceAlt
                    border.width: isDropTarget ? 2 : 1
                    border.color: isDropTarget || modelData.focused ? Theme.accent : Theme.border

                    ColumnLayout {
                        id: wsColInner
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: wsColCard.monName
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.bold: true
                                color: modelData.focused ? Theme.accent : Theme.text
                                Layout.fillWidth: true
                            }

                            ActionChip {
                                visible: wsColCard.otherMonitors.length > 0
                                text: "Move all here"
                                fontSize: 10
                                padX: 12
                                chipHeight: 22
                                mutedText: true
                                onClicked: MonitorService.moveAllWorkspacesTo(wsColCard.monName)
                            }
                        }

                        Text {
                            visible: wsColCard.monWorkspaces.length === 0
                            text: "No workspaces"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.textDim
                        }

                        Repeater {
                            model: wsColCard.monWorkspaces

                            delegate: Rectangle {
                                id: wsItem
                                required property var modelData
                                readonly property bool isBeingDragged: wsTab.dragWsId === wsItem.modelData.id
                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: Theme.radiusSm
                                color: wsDragArea.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.width: 1
                                border.color: isBeingDragged ? Theme.accent : Theme.borderSubtle
                                opacity: isBeingDragged ? 0.4 : 1.0

                                MouseArea {
                                    id: wsDragArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton
                                    cursorShape: isBeingDragged
                                        ? Qt.ClosedHandCursor
                                        : (wsColCard.otherMonitors.length > 0 ? Qt.OpenHandCursor : Qt.ArrowCursor)
                                    property real pressX: 0
                                    property real pressY: 0
                                    property bool started: false

                                    onPressed: mouse => {
                                        if (mouse.button !== Qt.LeftButton || wsColCard.otherMonitors.length === 0)
                                            return;
                                        pressX = mouse.x;
                                        pressY = mouse.y;
                                        started = false;
                                    }

                                    onPositionChanged: mouse => {
                                        if (!pressed || !(mouse.buttons & Qt.LeftButton) || wsColCard.otherMonitors.length === 0)
                                            return;
                                        if (!started) {
                                            if (Math.abs(mouse.x - pressX) + Math.abs(mouse.y - pressY) < 5)
                                                return;
                                            started = true;
                                            wsTab.dragWsId = wsItem.modelData.id;
                                            wsTab.dragWsName = wsItem.modelData.name;
                                            wsTab.dragWsSourceMon = wsColCard.monName;
                                        }
                                        const pt = mapToItem(wsTab, mouse.x, mouse.y);
                                        wsTab.dragWsX = pt.x;
                                        wsTab.dragWsY = pt.y;
                                        wsTab.dragWsHoverMon = wsTab.findMonitorColumnAt(pt.x, pt.y);
                                    }

                                    onReleased: {
                                        if (started && wsTab.dragWsId === wsItem.modelData.id) {
                                            const target = wsTab.dragWsHoverMon;
                                            const src = wsTab.dragWsSourceMon;
                                            const id = wsTab.dragWsId;
                                            wsTab.clearWsDrag();
                                            if (target.length > 0 && target !== src)
                                                MonitorService.moveWorkspace(id, target);
                                        } else {
                                            wsTab.clearWsDrag();
                                        }
                                        started = false;
                                    }

                                    onCanceled: {
                                        started = false;
                                        wsTab.clearWsDrag();
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 6
                                    spacing: 6

                                    Text {
                                        visible: wsColCard.otherMonitors.length > 0
                                        text: "󰇜"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        color: Theme.textDim
                                    }

                                    Text {
                                        text: "WS " + wsItem.modelData.name
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        color: Theme.text
                                        Layout.fillWidth: true
                                    }

                                    Repeater {
                                        model: wsColCard.otherMonitors

                                        delegate: ActionChip {
                                            required property string modelData
                                            text: "→ " + modelData
                                            fontSize: 10
                                            padX: 10
                                            chipHeight: 20
                                            mutedText: true
                                            onClicked: MonitorService.moveWorkspace(wsItem.modelData.id, modelData)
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

    // Floating ghost chip while dragging a workspace between monitor columns
    Rectangle {
        visible: wsTab.dragWsId >= 0
        x: Math.round(wsTab.dragWsX - width / 2)
        y: Math.round(wsTab.dragWsY - height / 2)
        z: 100
        implicitWidth: ghostWsRow.implicitWidth + 20
        implicitHeight: 28
        radius: Theme.radiusSm
        color: Theme.surface
        border.width: 1.5
        border.color: Theme.accent

        Row {
            id: ghostWsRow
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: "󰇜"
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: Theme.accent
            }

            Text {
                text: "WS " + wsTab.dragWsName
                font.family: Theme.fontSans
                font.pixelSize: 11
                font.bold: true
                color: Theme.text
            }
        }
    }
}

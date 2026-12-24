import QtQuick

Rectangle {
    id: canvasStage

    property var drafts: []
    property var spatialDrafts: []
    property var mirroredDrafts: []
    property var disabledDrafts: []
    property string selectedName: ""
    property var logicalSizeFn: null

    signal monitorSelected(string name)
    signal positionCommitted(string name, int x, int y)
    signal interactionStarted()

    // Live monitor drag state (kept off `drafts` during drag so delegates never rebuild)
    property string draggingName: ""
    property real dragLogX: 0
    property real dragLogY: 0
    property bool hasSnapX: false
    property real snapGuideX: 0
    property bool hasSnapY: false
    property real snapGuideY: 0

    // Cached canvas viewport transform (frozen while dragging)
    property real viewScale: 0.12
    property real viewOffsetX: 0
    property real viewOffsetY: 0

    radius: Theme.radiusMd
    color: Theme.bgSolid
    border.width: 1
    border.color: Theme.border
    clip: true

    function logicalSize(d) {
        if (logicalSizeFn)
            return logicalSizeFn(d);
        return { w: (d && d.width > 0) ? d.width : 1920, h: (d && d.height > 0) ? d.height : 1080 };
    }

    function workspaceCountFor(monName) {
        let c = 0;
        const ws = MonitorService.workspaces;
        for (let i = 0; i < ws.length; i++)
            if (ws[i].monitor === monName) c++;
        return c;
    }

    function recomputeViewport() {
        const stageW = width;
        const stageH = height;
        if (stageW <= 40 || stageH <= 40)
            return;

        const list = spatialDrafts;
        if (!list || list.length === 0) {
            viewScale = 0.12;
            viewOffsetX = stageW / 2;
            viewOffsetY = stageH / 2;
            return;
        }

        let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
        for (let i = 0; i < list.length; i++) {
            const d = list[i];
            const sz = logicalSize(d);
            if (d.x < minX) minX = d.x;
            if (d.y < minY) minY = d.y;
            if (d.x + sz.w > maxX) maxX = d.x + sz.w;
            if (d.y + sz.h > maxY) maxY = d.y + sz.h;
        }

        const spanW = Math.max(800, maxX - minX);
        const spanH = Math.max(500, maxY - minY);
        const totalW = spanW + Math.max(480, spanW * 0.28) * 2;
        const totalH = spanH + Math.max(320, spanH * 0.28) * 2;

        viewScale = Math.max(0.04, Math.min(stageW / totalW, stageH / totalH, 0.22));
        viewOffsetX = stageW / 2 - ((minX + maxX) / 2) * viewScale;
        viewOffsetY = stageH / 2 - ((minY + maxY) / 2) * viewScale;
    }

    function computeSnappedPosition(name, rawX, rawY) {
        const thresh = 18 / Math.max(0.04, viewScale);
        const myDraft = drafts.find(d => d.name === name);
        if (!myDraft)
            return { x: Math.round(rawX), y: Math.round(rawY), sx: false, gx: 0, sy: false, gy: 0 };

        const mySz = logicalSize(myDraft);
        let bestX = rawX, bestDx = thresh + 1, gx = 0, sx = false;
        let bestY = rawY, bestDy = thresh + 1, gy = 0, sy = false;

        const others = spatialDrafts;
        for (let i = 0; i < others.length; i++) {
            const o = others[i];
            if (o.name === name)
                continue;
            const oSz = logicalSize(o);

            const xCands = [
                [o.x + oSz.w, o.x + oSz.w],
                [o.x - mySz.w, o.x],
                [o.x, o.x],
                [o.x + oSz.w - mySz.w, o.x + oSz.w],
                [o.x + (oSz.w - mySz.w) / 2, o.x + oSz.w / 2]
            ];
            for (let j = 0; j < xCands.length; j++) {
                const dist = Math.abs(rawX - xCands[j][0]);
                if (dist < bestDx) {
                    bestDx = dist;
                    bestX = xCands[j][0];
                    gx = xCands[j][1];
                    sx = true;
                }
            }

            const yCands = [
                [o.y + oSz.h, o.y + oSz.h],
                [o.y - mySz.h, o.y],
                [o.y, o.y],
                [o.y + oSz.h - mySz.h, o.y + oSz.h],
                [o.y + (oSz.h - mySz.h) / 2, o.y + oSz.h / 2]
            ];
            for (let j = 0; j < yCands.length; j++) {
                const dist = Math.abs(rawY - yCands[j][0]);
                if (dist < bestDy) {
                    bestDy = dist;
                    bestY = yCands[j][0];
                    gy = yCands[j][1];
                    sy = true;
                }
            }
        }
        return { x: Math.round(bestX), y: Math.round(bestY), sx: sx, gx: gx, sy: sy, gy: gy };
    }

    onWidthChanged: if (draggingName === "") recomputeViewport()
    onHeightChanged: if (draggingName === "") recomputeViewport()
    onSpatialDraftsChanged: if (draggingName === "") recomputeViewport()

    Canvas {
        id: dotGrid
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.fillStyle = Theme.border;
            for (let x = 22; x < width; x += 22)
                for (let y = 22; y < height; y += 22)
                    ctx.fillRect(x, y, 1.5, 1.5);
        }
        Connections {
            target: Theme
            function onBorderChanged() { dotGrid.requestPaint(); }
        }
    }

    Rectangle {
        visible: canvasStage.draggingName !== "" && canvasStage.hasSnapX
        x: canvasStage.viewOffsetX + canvasStage.snapGuideX * canvasStage.viewScale
        y: 0
        width: 1
        height: parent.height
        color: Theme.accent
        opacity: 0.75
        z: 10
    }

    Rectangle {
        visible: canvasStage.draggingName !== "" && canvasStage.hasSnapY
        x: 0
        y: canvasStage.viewOffsetY + canvasStage.snapGuideY * canvasStage.viewScale
        width: parent.width
        height: 1
        color: Theme.accent
        opacity: 0.75
        z: 10
    }

    Rectangle {
        visible: canvasStage.draggingName !== ""
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 8
        z: 20
        implicitWidth: dragHudText.implicitWidth + 14
        implicitHeight: 22
        radius: Theme.radiusSm
        color: Theme.surface
        border.width: 1
        border.color: Theme.accent

        Text {
            id: dragHudText
            anchors.centerIn: parent
            text: canvasStage.draggingName + "  (" + Math.round(canvasStage.dragLogX) + ", " + Math.round(canvasStage.dragLogY) + ")"
            font.family: Theme.fontMono
            font.pixelSize: 10
            color: Theme.accent
        }
    }

    Repeater {
        model: canvasStage.spatialDrafts

        delegate: Rectangle {
            id: monTile
            required property var modelData
            readonly property var sz: canvasStage.logicalSize(modelData)
            readonly property bool isSelected: canvasStage.selectedName === modelData.name
            readonly property bool isDragged: canvasStage.draggingName === modelData.name
            readonly property real logX: isDragged ? canvasStage.dragLogX : modelData.x
            readonly property real logY: isDragged ? canvasStage.dragLogY : modelData.y
            readonly property int wsCount: canvasStage.workspaceCountFor(modelData.name)

            x: Math.round(canvasStage.viewOffsetX + logX * canvasStage.viewScale)
            y: Math.round(canvasStage.viewOffsetY + logY * canvasStage.viewScale)
            width: Math.max(76, Math.round(sz.w * canvasStage.viewScale))
            height: Math.max(54, Math.round(sz.h * canvasStage.viewScale))
            z: isDragged ? 15 : (isSelected ? 5 : 2)

            radius: Theme.radiusMd
            color: isSelected ? Theme.accentBg : Theme.surfaceAlt
            border.width: isSelected || isDragged ? 2 : 1
            border.color: isSelected || isDragged ? Theme.accent : Theme.border

            Rectangle {
                visible: modelData.focused
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 7
                width: 7
                height: 7
                radius: 4
                color: Theme.accent
            }

            Column {
                anchors.centerIn: parent
                width: parent.width - 14
                spacing: 2

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: modelData.name
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    color: isSelected ? Theme.accent : Theme.text
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    visible: monTile.height >= 66
                    text: sz.w + "×" + sz.h + " • " + modelData.scale + "×"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textMuted
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    visible: monTile.height >= 84
                    text: "(" + Math.round(logX) + ", " + Math.round(logY) + ")"
                        + (wsCount > 0 ? (" • " + wsCount + " ws") : "")
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textDim
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: isDragged ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real startStageX: 0
                property real startStageY: 0
                property real startLogX: 0
                property real startLogY: 0

                onPressed: mouse => {
                    canvasStage.interactionStarted();
                    canvasStage.monitorSelected(modelData.name);
                    const pt = mapToItem(canvasStage, mouse.x, mouse.y);
                    startStageX = pt.x;
                    startStageY = pt.y;
                    startLogX = modelData.x;
                    startLogY = modelData.y;
                    canvasStage.dragLogX = modelData.x;
                    canvasStage.dragLogY = modelData.y;
                    canvasStage.draggingName = modelData.name;
                    canvasStage.hasSnapX = false;
                    canvasStage.hasSnapY = false;
                }

                onPositionChanged: mouse => {
                    if (canvasStage.draggingName !== modelData.name)
                        return;
                    const pt = mapToItem(canvasStage, mouse.x, mouse.y);
                    const dx = (pt.x - startStageX) / Math.max(0.04, canvasStage.viewScale);
                    const dy = (pt.y - startStageY) / Math.max(0.04, canvasStage.viewScale);
                    const snapped = canvasStage.computeSnappedPosition(modelData.name, startLogX + dx, startLogY + dy);
                    canvasStage.dragLogX = snapped.x;
                    canvasStage.dragLogY = snapped.y;
                    canvasStage.hasSnapX = snapped.sx;
                    canvasStage.snapGuideX = snapped.gx;
                    canvasStage.hasSnapY = snapped.sy;
                    canvasStage.snapGuideY = snapped.gy;
                }

                onReleased: {
                    if (canvasStage.draggingName !== modelData.name)
                        return;
                    const finalX = Math.round(canvasStage.dragLogX);
                    const finalY = Math.round(canvasStage.dragLogY);
                    canvasStage.draggingName = "";
                    canvasStage.hasSnapX = false;
                    canvasStage.hasSnapY = false;
                    canvasStage.positionCommitted(modelData.name, finalX, finalY);
                }

                onCanceled: {
                    if (canvasStage.draggingName !== modelData.name)
                        return;
                    canvasStage.draggingName = "";
                    canvasStage.hasSnapX = false;
                    canvasStage.hasSnapY = false;
                }
            }
        }
    }

    // Mirrored & Disabled pills inside canvas
    Row {
        visible: canvasStage.mirroredDrafts.length > 0 || canvasStage.disabledDrafts.length > 0
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 8
        spacing: 6
        z: 20

        Repeater {
            model: canvasStage.mirroredDrafts
            delegate: ActionChip {
                required property var modelData
                text: "󰍺 " + modelData.name + " → " + modelData.mirror
                mono: true
                fontSize: 10
                chipHeight: 24
                active: canvasStage.selectedName === modelData.name
                onClicked: canvasStage.monitorSelected(modelData.name)
            }
        }

        Repeater {
            model: canvasStage.disabledDrafts
            delegate: ActionChip {
                required property var modelData
                text: "󰶐 " + modelData.name + " (off)"
                mono: true
                fontSize: 10
                chipHeight: 24
                variant: "danger"
                active: canvasStage.selectedName === modelData.name
                onClicked: canvasStage.monitorSelected(modelData.name)
            }
        }
    }

    Text {
        visible: canvasStage.spatialDrafts.length >= 2 && canvasStage.draggingName === ""
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 8
        text: "Drag displays to arrange • snaps to edges"
        font.family: Theme.fontSans
        font.pixelSize: 10
        color: Theme.textDim
    }
}

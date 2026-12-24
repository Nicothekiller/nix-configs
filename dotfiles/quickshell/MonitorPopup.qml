import QtQuick
import QtQuick.Layouts

ShellPopup {
    id: root

    popupId: "monitors"
    placement: "center"
    cardWidth: 840
    cardHeight: 640
    cardPadding: 16
    dimBackdrop: true
    exclusiveFocus: true
    layerNamespace: "quickshell-monitors"
    handleEscape: false

    // Editable drafts isolated from live IPC updates
    property var drafts: []
    property string selectedName: ""
    property string activeTab: "display" // "display" | "workspaces"
    property bool modeDropdownOpen: false
    property bool pendingResync: false

    // Live monitor drag state (kept off `drafts` during drag so delegates never rebuild)
    property string draggingName: ""
    property real dragLogX: 0
    property real dragLogY: 0
    property bool hasSnapX: false
    property real snapGuideX: 0
    property bool hasSnapY: false
    property real snapGuideY: 0

    // Workspace drag-and-drop state
    property int dragWsId: -1
    property string dragWsName: ""
    property string dragWsSourceMon: ""
    property string dragWsHoverMon: ""
    property real dragWsX: 0
    property real dragWsY: 0

    // Cached canvas viewport transform (frozen while dragging)
    property real viewScale: 0.12
    property real viewOffsetX: 0
    property real viewOffsetY: 0

    readonly property var selectedDraft: {
        for (let i = 0; i < drafts.length; i++) {
            if (drafts[i].name === selectedName)
                return drafts[i];
        }
        return drafts.length > 0 ? drafts[0] : null;
    }

    readonly property int enabledDraftCount: {
        let c = 0;
        for (let i = 0; i < drafts.length; i++)
            if (drafts[i].enabled) c++;
        return c;
    }

    readonly property var spatialDrafts: drafts.filter(d => d.enabled && !isEffectiveMirror(d))
    readonly property var mirroredDrafts: drafts.filter(d => d.enabled && isEffectiveMirror(d))
    readonly property var disabledDrafts: drafts.filter(d => !d.enabled)

    function clearWsDrag() {
        dragWsId = -1;
        dragWsName = "";
        dragWsSourceMon = "";
        dragWsHoverMon = "";
    }

    function findMonitorColumnAt(cardX, cardY) {
        const kids = wsRow.children;
        for (let i = 0; i < kids.length; i++) {
            const col = kids[i];
            if (!col || typeof col.monName !== "string" || col.monName.length === 0)
                continue;
            const pt = modalRoot.mapToItem(col, cardX, cardY);
            if (pt.x >= 0 && pt.x <= col.width && pt.y >= 0 && pt.y <= col.height)
                return col.monName;
        }
        return "";
    }

    function isEffectiveMirror(d) {
        if (!d || !d.enabled || !d.mirror || d.mirror.length === 0 || d.mirror === d.name)
            return false;
        for (let i = 0; i < drafts.length; i++) {
            const o = drafts[i];
            if (o.name === d.mirror && o.enabled && (!o.mirror || o.mirror.length === 0))
                return true;
        }
        return false;
    }

    function logicalSize(d) {
        let w = (d && d.width > 0) ? d.width : 1920;
        let h = (d && d.height > 0) ? d.height : 1080;
        if (d && typeof d.mode === "string") {
            const m = /^(\d+)x(\d+)/.exec(d.mode);
            if (m) {
                w = parseInt(m[1], 10);
                h = parseInt(m[2], 10);
            }
        }
        const s = Math.max(0.5, Number(d ? d.scale : 1) || 1);
        let lw = Math.round(w / s);
        let lh = Math.round(h / s);
        const tf = (d && d.transform) ? (d.transform % 4) : 0;
        if (tf === 1 || tf === 3) {
            const tmp = lw;
            lw = lh;
            lh = tmp;
        }
        return { w: lw, h: lh };
    }

    function workspaceCountFor(monName) {
        let c = 0;
        const ws = MonitorService.workspaces;
        for (let i = 0; i < ws.length; i++)
            if (ws[i].monitor === monName) c++;
        return c;
    }

    function makeDraftFromMonitor(mon) {
        return {
            name: mon.name,
            description: mon.description || "",
            width: mon.width || 1920,
            height: mon.height || 1080,
            refreshRate: mon.refreshRate || 60,
            mode: MonitorService.resolveLiveMode(mon),
            modes: mon.modes || [],
            x: Math.round(mon.x || 0),
            y: Math.round(mon.y || 0),
            scale: mon.scale || 1,
            transform: mon.transform || 0,
            vrr: mon.vrr || 0,
            vrrCapable: !!mon.vrrCapable,
            enabled: !mon.disabled,
            focused: !!mon.focused,
            mirror: mon.mirroredFrom || ""
        };
    }

    function syncDrafts(forceAll) {
        const live = MonitorService.monitors;
        const existing = {};
        for (let i = 0; i < drafts.length; i++)
            existing[drafts[i].name] = drafts[i];

        const next = [];
        for (let i = 0; i < live.length; i++) {
            const mon = live[i];
            if (!forceAll && existing[mon.name]) {
                const prev = existing[mon.name];
                next.push(Object.assign({}, prev, {
                    description: mon.description || "",
                    width: mon.width || prev.width,
                    height: mon.height || prev.height,
                    refreshRate: mon.refreshRate || prev.refreshRate,
                    modes: mon.modes || [],
                    vrrCapable: !!mon.vrrCapable,
                    focused: !!mon.focused
                }));
            } else {
                next.push(makeDraftFromMonitor(mon));
            }
        }
        drafts = next;

        if (!next.some(d => d.name === selectedName)) {
            const foc = next.find(d => d.focused);
            selectedName = foc ? foc.name : (next.length > 0 ? next[0].name : "");
        }
        recomputeViewport();
    }

    function updateDraft(name, patch) {
        drafts = drafts.map(d => d.name === name ? Object.assign({}, d, patch) : d);
        if (draggingName === "")
            recomputeViewport();
    }

    function recomputeViewport() {
        const stageW = canvasStage.width;
        const stageH = canvasStage.height;
        if (stageW <= 40 || stageH <= 40)
            return;

        const list = spatialDrafts;
        if (list.length === 0) {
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

    function presetExtend() {
        let cursorX = 0;
        drafts = drafts.map(d => {
            const copy = Object.assign({}, d, { enabled: true, mirror: "", x: cursorX, y: 0 });
            cursorX += logicalSize(copy).w;
            return copy;
        });
        recomputeViewport();
    }

    function presetMirrorAll() {
        if (drafts.length < 2)
            return;
        const primary = selectedName || drafts[0].name;
        drafts = drafts.map(d => Object.assign({}, d, {
            enabled: true,
            mirror: d.name === primary ? "" : primary,
            x: 0,
            y: 0
        }));
        recomputeViewport();
    }

    function presetOnlySelected() {
        if (drafts.length < 2 || !selectedName)
            return;
        drafts = drafts.map(d => {
            const isSel = d.name === selectedName;
            return Object.assign({}, d, {
                enabled: isSel,
                mirror: "",
                x: isSel ? 0 : d.x,
                y: isSel ? 0 : d.y
            });
        });
        recomputeViewport();
    }

    Component.onCompleted: {
        pendingResync = true;
        MonitorService.refresh();
        syncDrafts(true);
        modalRoot.forceActiveFocus();
    }

    Connections {
        target: MonitorService

        function onMonitorsChanged() {
            const force = root.pendingResync;
            root.pendingResync = false;
            root.syncDrafts(force);
        }

        function onRevertRevisionChanged() {
            root.pendingResync = true;
        }
    }

    Item {
        id: modalRoot
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: {
            if (root.modeDropdownOpen)
                root.modeDropdownOpen = false;
            else
                ShellState.closeAll();
        }

        MouseArea {
            anchors.fill: parent
            z: -1
            onClicked: root.modeDropdownOpen = false
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            // === HEADER ===
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰍹"
                    font.family: Theme.fontMono
                    font.pixelSize: 18
                    color: Theme.accent
                }

                Text {
                    text: "Displays"
                    font.family: Theme.fontSans
                    font.pixelSize: 15
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    text: root.drafts.length + (root.drafts.length === 1 ? " display" : " displays")
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: Theme.textMuted
                    Layout.leftMargin: 4
                }

                Item { Layout.fillWidth: true }

                RowLayout {
                    spacing: 6

                    ActionChip {
                        text: "󰈈 Identify"
                        chipHeight: 26
                        padX: 16
                        onClicked: MonitorService.triggerIdentify()
                    }

                    ActionChip {
                        visible: root.drafts.length >= 2
                        text: "Extend"
                        chipHeight: 26
                        onClicked: root.presetExtend()
                    }

                    ActionChip {
                        visible: root.drafts.length >= 2
                        text: "Mirror"
                        chipHeight: 26
                        onClicked: root.presetMirrorAll()
                    }

                    ActionChip {
                        visible: root.drafts.length >= 2 && root.selectedDraft !== null
                        text: "Only " + (root.selectedDraft ? root.selectedDraft.name : "")
                        chipHeight: 26
                        onClicked: root.presetOnlySelected()
                    }

                    ActionChip {
                        text: "󰑐"
                        mono: true
                        fontSize: 13
                        chipHeight: 26
                        implicitWidth: 26
                        mutedText: true
                        onClicked: {
                            root.pendingResync = true;
                            MonitorService.refresh();
                        }
                    }

                    ActionChip {
                        text: "󰅖"
                        mono: true
                        fontSize: 14
                        chipHeight: 26
                        implicitWidth: 26
                        variant: "danger"
                        onClicked: ShellState.closeAll()
                    }
                }
            }

            // === 15-SECOND KEEP / REVERT COUNTDOWN BANNER ===
            Rectangle {
                visible: MonitorService.confirmPending
                Layout.fillWidth: true
                implicitHeight: 38
                radius: Theme.radiusMd
                color: Theme.accentBg
                border.width: 1
                border.color: Theme.accent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 10

                    Text {
                        text: "󰔟"
                        font.family: Theme.fontMono
                        font.pixelSize: 15
                        color: Theme.accent
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Keep new display settings? Reverting in " + MonitorService.confirmSeconds + "s"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.text
                    }

                    ActionChip {
                        text: "Revert"
                        variant: "danger"
                        active: true
                        chipHeight: 24
                        padX: 16
                        onClicked: {
                            root.pendingResync = true;
                            MonitorService.revert();
                        }
                    }

                    ActionChip {
                        text: "Keep"
                        variant: "primary"
                        chipHeight: 24
                        padX: 18
                        onClicked: MonitorService.keepChanges()
                    }
                }
            }

            // === GRAPHICAL DRAG-AND-DROP ARRANGEMENT CANVAS ===
            Rectangle {
                id: canvasStage
                Layout.fillWidth: true
                Layout.preferredHeight: 230
                Layout.minimumHeight: 190
                radius: Theme.radiusMd
                color: Theme.bgSolid
                border.width: 1
                border.color: Theme.border
                clip: true

                onWidthChanged: if (root.draggingName === "") root.recomputeViewport()
                onHeightChanged: if (root.draggingName === "") root.recomputeViewport()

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
                    visible: root.draggingName !== "" && root.hasSnapX
                    x: root.viewOffsetX + root.snapGuideX * root.viewScale
                    y: 0
                    width: 1
                    height: parent.height
                    color: Theme.accent
                    opacity: 0.75
                    z: 10
                }

                Rectangle {
                    visible: root.draggingName !== "" && root.hasSnapY
                    x: 0
                    y: root.viewOffsetY + root.snapGuideY * root.viewScale
                    width: parent.width
                    height: 1
                    color: Theme.accent
                    opacity: 0.75
                    z: 10
                }

                Rectangle {
                    visible: root.draggingName !== ""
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
                        text: root.draggingName + "  (" + Math.round(root.dragLogX) + ", " + Math.round(root.dragLogY) + ")"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.accent
                    }
                }

                Repeater {
                    model: root.spatialDrafts

                    delegate: Rectangle {
                        id: monTile
                        required property var modelData
                        readonly property var sz: root.logicalSize(modelData)
                        readonly property bool isSelected: root.selectedName === modelData.name
                        readonly property bool isDragged: root.draggingName === modelData.name
                        readonly property real logX: isDragged ? root.dragLogX : modelData.x
                        readonly property real logY: isDragged ? root.dragLogY : modelData.y
                        readonly property int wsCount: root.workspaceCountFor(modelData.name)

                        x: Math.round(root.viewOffsetX + logX * root.viewScale)
                        y: Math.round(root.viewOffsetY + logY * root.viewScale)
                        width: Math.max(76, Math.round(sz.w * root.viewScale))
                        height: Math.max(54, Math.round(sz.h * root.viewScale))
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
                                root.modeDropdownOpen = false;
                                root.selectedName = modelData.name;
                                const pt = mapToItem(canvasStage, mouse.x, mouse.y);
                                startStageX = pt.x;
                                startStageY = pt.y;
                                startLogX = modelData.x;
                                startLogY = modelData.y;
                                root.dragLogX = modelData.x;
                                root.dragLogY = modelData.y;
                                root.draggingName = modelData.name;
                                root.hasSnapX = false;
                                root.hasSnapY = false;
                            }

                            onPositionChanged: mouse => {
                                if (root.draggingName !== modelData.name)
                                    return;
                                const pt = mapToItem(canvasStage, mouse.x, mouse.y);
                                const dx = (pt.x - startStageX) / Math.max(0.04, root.viewScale);
                                const dy = (pt.y - startStageY) / Math.max(0.04, root.viewScale);
                                const snapped = root.computeSnappedPosition(modelData.name, startLogX + dx, startLogY + dy);
                                root.dragLogX = snapped.x;
                                root.dragLogY = snapped.y;
                                root.hasSnapX = snapped.sx;
                                root.snapGuideX = snapped.gx;
                                root.hasSnapY = snapped.sy;
                                root.snapGuideY = snapped.gy;
                            }

                            onReleased: {
                                if (root.draggingName !== modelData.name)
                                    return;
                                const finalX = Math.round(root.dragLogX);
                                const finalY = Math.round(root.dragLogY);
                                root.draggingName = "";
                                root.hasSnapX = false;
                                root.hasSnapY = false;
                                root.updateDraft(modelData.name, { x: finalX, y: finalY });
                            }

                            onCanceled: {
                                if (root.draggingName !== modelData.name)
                                    return;
                                root.draggingName = "";
                                root.hasSnapX = false;
                                root.hasSnapY = false;
                            }
                        }
                    }
                }

                // Mirrored & Disabled pills inside canvas
                Row {
                    visible: root.mirroredDrafts.length > 0 || root.disabledDrafts.length > 0
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    spacing: 6
                    z: 20

                    Repeater {
                        model: root.mirroredDrafts
                        delegate: ActionChip {
                            required property var modelData
                            text: "󰍺 " + modelData.name + " → " + modelData.mirror
                            mono: true
                            fontSize: 10
                            chipHeight: 24
                            active: root.selectedName === modelData.name
                            onClicked: root.selectedName = modelData.name
                        }
                    }

                    Repeater {
                        model: root.disabledDrafts
                        delegate: ActionChip {
                            required property var modelData
                            text: "󰶐 " + modelData.name + " (off)"
                            mono: true
                            fontSize: 10
                            chipHeight: 24
                            variant: "danger"
                            active: root.selectedName === modelData.name
                            onClicked: root.selectedName = modelData.name
                        }
                    }
                }

                Text {
                    visible: root.spatialDrafts.length >= 2 && root.draggingName === ""
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    text: "Drag displays to arrange • snaps to edges"
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    color: Theme.textDim
                }
            }

            // === TAB SWITCHER ===
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "display", label: "󰒓  Display Settings" },
                        { id: "workspaces", label: "󰖯  Workspaces" }
                    ]

                    delegate: ActionChip {
                        required property var modelData
                        text: modelData.label
                        fontSize: 12
                        padX: 18
                        variant: "ghost"
                        active: root.activeTab === modelData.id
                        mutedText: root.activeTab !== modelData.id
                        onClicked: {
                            root.modeDropdownOpen = false;
                            root.activeTab = modelData.id;
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.activeTab === "display" && root.selectedDraft !== null
                    text: root.selectedDraft
                        ? (root.selectedDraft.name + (root.selectedDraft.description ? ("  •  " + root.selectedDraft.description) : ""))
                        : ""
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: Theme.textMuted
                    elide: Text.ElideRight
                    Layout.maximumWidth: 360
                }
            }

            // === TAB BODY ===
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // --- DISPLAY SETTINGS TAB ---
                Flickable {
                    visible: root.activeTab === "display" && root.selectedDraft !== null
                    anchors.fill: parent
                    contentHeight: inspectorCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: inspectorCol
                        width: parent.width
                        spacing: 10

                        readonly property var d: root.selectedDraft
                        readonly property bool isMirroring: d ? root.isEffectiveMirror(d) : false
                        readonly property bool canDisable: d ? (!d.enabled || root.enabledDraftCount > 1) : false

                        // Row 1: Enable toggle + Mirror pills
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            ActionChip {
                                text: inspectorCol.d && inspectorCol.d.enabled ? "󰄬  Enabled" : "󰶐  Disabled"
                                fontSize: 12
                                chipHeight: 30
                                padX: 16
                                active: inspectorCol.d && inspectorCol.d.enabled
                                mutedText: !(inspectorCol.d && inspectorCol.d.enabled)
                                enabled: inspectorCol.canDisable
                                onClicked: {
                                    if (inspectorCol.d)
                                        root.updateDraft(inspectorCol.d.name, { enabled: !inspectorCol.d.enabled });
                                }
                            }

                            RowLayout {
                                visible: root.drafts.length >= 2 && inspectorCol.d && inspectorCol.d.enabled
                                spacing: 6

                                Text {
                                    text: "Mirror:"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    color: Theme.textMuted
                                }

                                ActionChip {
                                    text: "Off (Extend)"
                                    active: !inspectorCol.isMirroring
                                    mutedText: inspectorCol.isMirroring
                                    onClicked: root.updateDraft(inspectorCol.d.name, { mirror: "" })
                                }

                                Repeater {
                                    model: {
                                        if (!inspectorCol.d)
                                            return [];
                                        return root.drafts
                                            .filter(o => o.name !== inspectorCol.d.name && o.enabled && (!o.mirror || o.mirror.length === 0))
                                            .map(o => o.name);
                                    }

                                    delegate: ActionChip {
                                        required property string modelData
                                        text: modelData
                                        mono: true
                                        active: inspectorCol.d && inspectorCol.d.mirror === modelData
                                        mutedText: !(inspectorCol.d && inspectorCol.d.mirror === modelData)
                                        onClicked: root.updateDraft(inspectorCol.d.name, { mirror: modelData })
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        Text {
                            visible: inspectorCol.d && (!inspectorCol.d.enabled || inspectorCol.isMirroring)
                            text: !inspectorCol.d
                                ? ""
                                : (!inspectorCol.d.enabled
                                    ? "Display is disabled. Toggle Enabled above to configure mode and position."
                                    : ("Mirroring " + inspectorCol.d.mirror + " — resolution, scale, and position are inherited from the source."))
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            color: Theme.textMuted
                            Layout.topMargin: 4
                        }

                        // Row 2: Mode selector + Scale
                        RowLayout {
                            visible: inspectorCol.d && inspectorCol.d.enabled && !inspectorCol.isMirroring
                            Layout.fillWidth: true
                            spacing: 14

                            ColumnLayout {
                                Layout.preferredWidth: 240
                                spacing: 4

                                Text {
                                    text: "Resolution & Refresh"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 30
                                    radius: Theme.radiusSm
                                    color: Theme.surfaceAlt
                                    border.width: 1
                                    border.color: root.modeDropdownOpen ? Theme.accent : Theme.border

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: inspectorCol.d ? inspectorCol.d.mode : "preferred"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: Theme.text
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: root.modeDropdownOpen ? "󰅃" : "󰅀"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 13
                                            color: Theme.textMuted
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.modeDropdownOpen = !root.modeDropdownOpen
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    text: "Scale (" + (inspectorCol.d ? inspectorCol.d.scale : 1) + "×)"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }

                                RowLayout {
                                    spacing: 5

                                    Repeater {
                                        model: [1, 1.25, 1.5, 1.75, 2]

                                        delegate: ActionChip {
                                            required property real modelData
                                            text: modelData + "×"
                                            mono: true
                                            chipHeight: 30
                                            implicitWidth: 42
                                            active: inspectorCol.d && Math.abs(inspectorCol.d.scale - modelData) < 0.01
                                            onClicked: root.updateDraft(inspectorCol.d.name, { scale: modelData })
                                        }
                                    }

                                    ActionChip {
                                        text: "−"
                                        mono: true
                                        fontSize: 13
                                        chipHeight: 30
                                        implicitWidth: 28
                                        onClicked: {
                                            const next = Math.max(0.5, Math.round(((inspectorCol.d.scale || 1) - 0.05) * 100) / 100);
                                            root.updateDraft(inspectorCol.d.name, { scale: next });
                                        }
                                    }

                                    ActionChip {
                                        text: "+"
                                        mono: true
                                        fontSize: 13
                                        chipHeight: 30
                                        implicitWidth: 28
                                        onClicked: {
                                            const next = Math.min(3.0, Math.round(((inspectorCol.d.scale || 1) + 0.05) * 100) / 100);
                                            root.updateDraft(inspectorCol.d.name, { scale: next });
                                        }
                                    }
                                }
                            }
                        }

                        // Inline expandable mode list
                        Rectangle {
                            visible: root.modeDropdownOpen && inspectorCol.d && inspectorCol.d.enabled && !inspectorCol.isMirroring
                            Layout.fillWidth: true
                            implicitHeight: Math.min(130, modeListView.contentHeight + 8)
                            radius: Theme.radiusSm
                            color: Theme.bgSolid
                            border.width: 1
                            border.color: Theme.accent
                            clip: true

                            ListView {
                                id: modeListView
                                anchors.fill: parent
                                anchors.margins: 4
                                spacing: 2
                                model: inspectorCol.d ? ["preferred", "highres", "highrr"].concat(inspectorCol.d.modes || []) : []

                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool isCur: inspectorCol.d && inspectorCol.d.mode === modelData
                                    width: modeListView.width
                                    height: 26
                                    radius: Theme.radiusSm
                                    color: isCur ? Theme.accentBg : (mItemArea.containsMouse ? Theme.surfaceHover : "transparent")

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        text: modelData
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        color: isCur ? Theme.accent : Theme.text
                                    }

                                    MouseArea {
                                        id: mItemArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.updateDraft(inspectorCol.d.name, { mode: modelData });
                                            root.modeDropdownOpen = false;
                                        }
                                    }
                                }
                            }
                        }

                        // Row 3: Rotation + VRR + Position (X, Y)
                        RowLayout {
                            visible: inspectorCol.d && inspectorCol.d.enabled && !inspectorCol.isMirroring
                            Layout.fillWidth: true
                            spacing: 14

                            ColumnLayout {
                                spacing: 4

                                Text {
                                    text: "Rotation"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }

                                RowLayout {
                                    spacing: 4

                                    Repeater {
                                        model: [
                                            { val: 0, lbl: "0°" },
                                            { val: 1, lbl: "90°" },
                                            { val: 2, lbl: "180°" },
                                            { val: 3, lbl: "270°" }
                                        ]

                                        delegate: ActionChip {
                                            required property var modelData
                                            text: modelData.lbl
                                            mono: true
                                            implicitWidth: 42
                                            active: inspectorCol.d && (inspectorCol.d.transform % 4) === modelData.val
                                            onClicked: root.updateDraft(inspectorCol.d.name, { transform: modelData.val })
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                spacing: 4

                                Text {
                                    text: "Adaptive Sync (VRR)" + (inspectorCol.d && inspectorCol.d.vrrCapable ? "" : " • N/A")
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }

                                RowLayout {
                                    spacing: 4

                                    Repeater {
                                        model: [
                                            { val: 0, lbl: "Off" },
                                            { val: 1, lbl: "On" },
                                            { val: 2, lbl: "Fullscreen" }
                                        ]

                                        delegate: ActionChip {
                                            required property var modelData
                                            text: modelData.lbl
                                            active: inspectorCol.d && inspectorCol.d.vrr === modelData.val
                                            onClicked: root.updateDraft(inspectorCol.d.name, { vrr: modelData.val })
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    text: "Position (px)"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }

                                RowLayout {
                                    spacing: 6

                                    Repeater {
                                        model: [
                                            { axis: "x", label: "X" },
                                            { axis: "y", label: "Y" }
                                        ]

                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property string axis: modelData.axis
                                            implicitWidth: 90
                                            implicitHeight: 28
                                            radius: Theme.radiusSm
                                            color: Theme.surfaceAlt
                                            border.width: 1
                                            border.color: coordInput.activeFocus ? Theme.accent : Theme.border

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 6
                                                spacing: 5

                                                Text {
                                                    text: modelData.label
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: coordInput.activeFocus ? Theme.accent : Theme.textDim
                                                }

                                                TextInput {
                                                    id: coordInput
                                                    Layout.fillWidth: true
                                                    verticalAlignment: Text.AlignVCenter
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 11
                                                    color: Theme.text
                                                    selectByMouse: true
                                                    onTextEdited: {
                                                        if (/^-?\d+$/.test(text.trim()) && inspectorCol.d) {
                                                            const patch = {};
                                                            patch[axis] = parseInt(text.trim(), 10);
                                                            root.updateDraft(inspectorCol.d.name, patch);
                                                        }
                                                    }
                                                    onEditingFinished: {
                                                        const v = parseInt(text.trim(), 10);
                                                        if (!isNaN(v) && inspectorCol.d) {
                                                            const patch = {};
                                                            patch[axis] = v;
                                                            root.updateDraft(inspectorCol.d.name, patch);
                                                        } else if (inspectorCol.d) {
                                                            text = String(inspectorCol.d[axis]);
                                                        }
                                                    }
                                                }
                                            }

                                            Binding {
                                                target: coordInput
                                                property: "text"
                                                value: inspectorCol.d ? String(inspectorCol.d[axis]) : "0"
                                                when: !coordInput.activeFocus
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // --- WORKSPACES TAB ---
                Flickable {
                    visible: root.activeTab === "workspaces"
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
                                readonly property bool isDropTarget: root.dragWsId >= 0
                                    && root.dragWsHoverMon === monName
                                    && root.dragWsSourceMon !== monName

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
                                            font.family: Theme.fontMono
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
                                            readonly property bool isBeingDragged: root.dragWsId === wsItem.modelData.id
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
                                                cursorShape: isBeingDragged
                                                    ? Qt.ClosedHandCursor
                                                    : (wsColCard.otherMonitors.length > 0 ? Qt.OpenHandCursor : Qt.ArrowCursor)
                                                property real pressX: 0
                                                property real pressY: 0
                                                property bool started: false

                                                onPressed: mouse => {
                                                    if (wsColCard.otherMonitors.length === 0)
                                                        return;
                                                    pressX = mouse.x;
                                                    pressY = mouse.y;
                                                    started = false;
                                                }

                                                onPositionChanged: mouse => {
                                                    if (wsColCard.otherMonitors.length === 0)
                                                        return;
                                                    if (!started) {
                                                        if (Math.abs(mouse.x - pressX) + Math.abs(mouse.y - pressY) < 5)
                                                            return;
                                                        started = true;
                                                        root.dragWsId = wsItem.modelData.id;
                                                        root.dragWsName = wsItem.modelData.name;
                                                        root.dragWsSourceMon = wsColCard.monName;
                                                    }
                                                    const pt = mapToItem(modalRoot, mouse.x, mouse.y);
                                                    root.dragWsX = pt.x;
                                                    root.dragWsY = pt.y;
                                                    root.dragWsHoverMon = root.findMonitorColumnAt(pt.x, pt.y);
                                                }

                                                onReleased: {
                                                    if (started && root.dragWsId === wsItem.modelData.id) {
                                                        const target = root.dragWsHoverMon;
                                                        const src = root.dragWsSourceMon;
                                                        const id = root.dragWsId;
                                                        root.clearWsDrag();
                                                        if (target.length > 0 && target !== src)
                                                            MonitorService.moveWorkspace(id, target);
                                                    } else {
                                                        root.clearWsDrag();
                                                    }
                                                    started = false;
                                                }

                                                onCanceled: {
                                                    started = false;
                                                    root.clearWsDrag();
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
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 11
                                                    color: Theme.text
                                                    Layout.fillWidth: true
                                                }

                                                Repeater {
                                                    model: wsColCard.otherMonitors

                                                    delegate: ActionChip {
                                                        required property string modelData
                                                        text: "→ " + modelData
                                                        mono: true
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
            }

            // === DIVIDER ===
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.borderSubtle
            }

            // === FOOTER ===
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: MonitorService.errorText.length > 0
                        ? MonitorService.errorText
                        : (MonitorService.statusText.length > 0
                            ? MonitorService.statusText
                            : "Runtime by default • Save writes ~/.config/hypr/monitors-plugin.lua")
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: MonitorService.errorText.length > 0 ? Theme.danger : Theme.textMuted
                }

                ActionChip {
                    visible: MonitorService.hasSnapshot && !MonitorService.confirmPending
                    text: "󰕌 Revert"
                    fontSize: 12
                    chipHeight: 30
                    padX: 16
                    onClicked: {
                        root.pendingResync = true;
                        MonitorService.revert();
                    }
                }

                ActionChip {
                    text: "Copy Lua"
                    fontSize: 12
                    chipHeight: 30
                    padX: 16
                    onClicked: MonitorService.copyLua(root.drafts)
                }

                ActionChip {
                    visible: MonitorService.hasSavedConfig
                    text: "󰆴 Clear Saved"
                    variant: "danger"
                    chipHeight: 30
                    onClicked: MonitorService.clearSavedConfig()
                }

                ActionChip {
                    text: "󰆓 Save"
                    fontSize: 12
                    chipHeight: 30
                    padX: 16
                    onClicked: MonitorService.saveToDisk(root.drafts)
                }

                ActionChip {
                    text: MonitorService.busy ? "Applying…" : "Apply"
                    variant: "primary"
                    fontSize: 12
                    chipHeight: 30
                    padX: 24
                    enabled: !MonitorService.busy
                    onClicked: {
                        root.pendingResync = true;
                        MonitorService.applyDrafts(root.drafts);
                    }
                }
            }
        }

        // Floating ghost chip while dragging a workspace between monitor columns
        Rectangle {
            visible: root.dragWsId >= 0
            x: Math.round(root.dragWsX - width / 2)
            y: Math.round(root.dragWsY - height / 2)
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
                    text: "WS " + root.dragWsName
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.text
                }
            }
        }
    }
}

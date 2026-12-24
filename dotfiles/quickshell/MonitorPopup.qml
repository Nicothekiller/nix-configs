import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: ShellState.activePopup === "monitors"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-monitors"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    // Local editable drafts (isolated from live polling so drags/edits are never clobbered)
    property var drafts: []
    property string selectedName: ""
    property string activeTab: "display" // "display" | "workspaces"
    property bool modeDropdownOpen: false
    property bool pendingResync: false

    // Live drag state (kept off `drafts` during drag so delegates never rebuild mid-drag)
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

    function clearWsDrag() {
        dragWsId = -1;
        dragWsName = "";
        dragWsSourceMon = "";
        dragWsHoverMon = "";
    }

    function findMonitorColumnAt(modalX, modalY) {
        const kids = wsRow.children;
        for (let i = 0; i < kids.length; i++) {
            const col = kids[i];
            if (!col || typeof col.monName !== "string" || col.monName.length === 0)
                continue;
            const pt = modalCard.mapToItem(col, modalX, modalY);
            if (pt.x >= 0 && pt.x <= col.width && pt.y >= 0 && pt.y <= col.height)
                return col.monName;
        }
        return "";
    }

    // Cached viewport transform (frozen while dragging so canvas stays rock-solid)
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
        for (let i = 0; i < drafts.length; i++) {
            if (drafts[i].enabled)
                c++;
        }
        return c;
    }

    readonly property var spatialDrafts: {
        const out = [];
        for (let i = 0; i < drafts.length; i++) {
            const d = drafts[i];
            if (d.enabled && !isEffectiveMirror(d))
                out.push(d);
        }
        return out;
    }

    readonly property var mirroredDrafts: {
        const out = [];
        for (let i = 0; i < drafts.length; i++) {
            const d = drafts[i];
            if (d.enabled && isEffectiveMirror(d))
                out.push(d);
        }
        return out;
    }

    readonly property var disabledDrafts: {
        const out = [];
        for (let i = 0; i < drafts.length; i++) {
            if (!drafts[i].enabled)
                out.push(drafts[i]);
        }
        return out;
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
        for (let i = 0; i < ws.length; i++) {
            if (ws[i].monitor === monName)
                c++;
        }
        return c;
    }

    function makeDraftFromMonitor(mon) {
        return {
            name: mon.name,
            description: mon.description || "",
            make: mon.make || "",
            model: mon.model || "",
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
        const existingByName = {};
        for (let i = 0; i < drafts.length; i++)
            existingByName[drafts[i].name] = drafts[i];

        const next = [];
        for (let i = 0; i < live.length; i++) {
            const mon = live[i];
            if (!forceAll && existingByName[mon.name]) {
                const prev = existingByName[mon.name];
                next.push({
                    name: mon.name,
                    description: mon.description || "",
                    make: mon.make || "",
                    model: mon.model || "",
                    width: mon.width || prev.width,
                    height: mon.height || prev.height,
                    refreshRate: mon.refreshRate || prev.refreshRate,
                    mode: prev.mode,
                    modes: mon.modes || [],
                    x: prev.x,
                    y: prev.y,
                    scale: prev.scale,
                    transform: prev.transform,
                    vrr: prev.vrr,
                    vrrCapable: !!mon.vrrCapable,
                    enabled: prev.enabled,
                    focused: !!mon.focused,
                    mirror: prev.mirror
                });
            } else {
                next.push(makeDraftFromMonitor(mon));
            }
        }
        drafts = next;

        // Keep selectedName valid (prefer focused monitor if unset/gone)
        let found = false;
        for (let i = 0; i < next.length; i++) {
            if (next[i].name === selectedName) {
                found = true;
                break;
            }
        }
        if (!found) {
            selectedName = "";
            for (let i = 0; i < next.length; i++) {
                if (next[i].focused) {
                    selectedName = next[i].name;
                    break;
                }
            }
            if (!selectedName && next.length > 0)
                selectedName = next[0].name;
        }
        recomputeViewport();
    }

    function updateDraft(name, patch) {
        const next = [];
        for (let i = 0; i < drafts.length; i++) {
            const d = drafts[i];
            if (d.name === name) {
                const copy = Object.assign({}, d, patch);
                next.push(copy);
            } else {
                next.push(d);
            }
        }
        drafts = next;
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
        // Leave generous breathing room so users can drag monitors around each other
        const padX = Math.max(480, spanW * 0.28);
        const padY = Math.max(320, spanH * 0.28);
        const totalW = spanW + padX * 2;
        const totalH = spanH + padY * 2;

        const s = Math.min(stageW / totalW, stageH / totalH, 0.22);
        const cx = (minX + maxX) / 2;
        const cy = (minY + maxY) / 2;

        viewScale = Math.max(0.04, s);
        viewOffsetX = stageW / 2 - cx * viewScale;
        viewOffsetY = stageH / 2 - cy * viewScale;
    }

    // Snap dragged monitor magnetically to edges & alignments of other monitors
    function computeSnappedPosition(name, rawX, rawY) {
        const thresh = 18 / Math.max(0.04, viewScale);
        let myDraft = null;
        for (let i = 0; i < drafts.length; i++) {
            if (drafts[i].name === name) {
                myDraft = drafts[i];
                break;
            }
        }
        if (!myDraft)
            return { x: Math.round(rawX), y: Math.round(rawY), sx: false, gx: 0, sy: false, gy: 0 };

        const mySz = logicalSize(myDraft);
        let bestX = rawX;
        let bestDx = thresh + 1;
        let gx = 0;
        let sx = false;

        let bestY = rawY;
        let bestDy = thresh + 1;
        let gy = 0;
        let sy = false;

        const others = spatialDrafts;
        for (let i = 0; i < others.length; i++) {
            const o = others[i];
            if (o.name === name)
                continue;
            const oSz = logicalSize(o);

            // Candidate X positions: [targetX, guideLineX]
            const xCands = [
                [o.x + oSz.w, o.x + oSz.w],               // left flush to other's right
                [o.x - mySz.w, o.x],                      // right flush to other's left
                [o.x, o.x],                               // left-align
                [o.x + oSz.w - mySz.w, o.x + oSz.w],      // right-align
                [o.x + (oSz.w - mySz.w) / 2, o.x + oSz.w / 2] // center-X align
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

            // Candidate Y positions: [targetY, guideLineY]
            const yCands = [
                [o.y + oSz.h, o.y + oSz.h],               // top flush to other's bottom
                [o.y - mySz.h, o.y],                      // bottom flush to other's top
                [o.y, o.y],                               // top-align
                [o.y + oSz.h - mySz.h, o.y + oSz.h],      // bottom-align
                [o.y + (oSz.h - mySz.h) / 2, o.y + oSz.h / 2] // center-Y align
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

        return {
            x: Math.round(bestX),
            y: Math.round(bestY),
            sx: sx,
            gx: gx,
            sy: sy,
            gy: gy
        };
    }

    // Nomadic quick presets
    function presetExtend() {
        let cursorX = 0;
        const next = [];
        for (let i = 0; i < drafts.length; i++) {
            const copy = Object.assign({}, drafts[i], {
                enabled: true,
                mirror: "",
                x: cursorX,
                y: 0
            });
            cursorX += logicalSize(copy).w;
            next.push(copy);
        }
        drafts = next;
        recomputeViewport();
    }

    function presetMirrorAll() {
        if (drafts.length < 2)
            return;
        const primary = selectedName || drafts[0].name;
        const next = [];
        for (let i = 0; i < drafts.length; i++) {
            const d = drafts[i];
            next.push(Object.assign({}, d, {
                enabled: true,
                mirror: d.name === primary ? "" : primary,
                x: 0,
                y: 0
            }));
        }
        drafts = next;
        recomputeViewport();
    }

    function presetOnlySelected() {
        if (drafts.length < 2 || !selectedName)
            return;
        const next = [];
        for (let i = 0; i < drafts.length; i++) {
            const d = drafts[i];
            const isSel = d.name === selectedName;
            next.push(Object.assign({}, d, {
                enabled: isSel,
                mirror: "",
                x: isSel ? 0 : d.x,
                y: isSel ? 0 : d.y
            }));
        }
        drafts = next;
        recomputeViewport();
    }

    onVisibleChanged: {
        if (visible) {
            modeDropdownOpen = false;
            pendingResync = true;
            MonitorService.refresh();
            syncDrafts(true);
            modalCard.forceActiveFocus();
        } else {
            modeDropdownOpen = false;
            draggingName = "";
            hasSnapX = false;
            hasSnapY = false;
            clearWsDrag();
        }
    }

    Connections {
        target: MonitorService

        function onMonitorsChanged() {
            if (!root.visible)
                return;
            const force = root.pendingResync;
            root.pendingResync = false;
            root.syncDrafts(force);
        }

        function onRevertRevisionChanged() {
            root.pendingResync = true;
        }
    }

    // Backdrop click to dismiss
    Rectangle {
        anchors.fill: parent
        color: "#66000000"

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }
    }

    // Centered modal card
    Rectangle {
        id: modalCard
        width: Math.min(840, parent.width - 48)
        height: Math.min(640, parent.height - 72)
        anchors.centerIn: parent
        radius: Theme.radiusLg
        color: Theme.surface
        border.width: 1
        border.color: Theme.border
        focus: true

        Keys.onEscapePressed: {
            if (root.modeDropdownOpen) {
                root.modeDropdownOpen = false;
            } else {
                ShellState.closeAll();
            }
        }

        // Absorb clicks inside modal
        MouseArea {
            anchors.fill: parent
            onClicked: root.modeDropdownOpen = false
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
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

                // Quick nomadic presets
                RowLayout {
                    spacing: 6

                    // Identify button
                    Rectangle {
                        implicitWidth: idLabel.implicitWidth + 16
                        implicitHeight: 26
                        radius: Theme.radiusSm
                        color: idArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: idLabel
                            anchors.centerIn: parent
                            text: "󰈈 Identify"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.text
                        }

                        MouseArea {
                            id: idArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MonitorService.triggerIdentify()
                        }
                    }

                    // Extend preset
                    Rectangle {
                        visible: root.drafts.length >= 2
                        implicitWidth: extLabel.implicitWidth + 14
                        implicitHeight: 26
                        radius: Theme.radiusSm
                        color: extArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: extLabel
                            anchors.centerIn: parent
                            text: "Extend"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.text
                        }

                        MouseArea {
                            id: extArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.presetExtend()
                        }
                    }

                    // Mirror preset
                    Rectangle {
                        visible: root.drafts.length >= 2
                        implicitWidth: mirLabel.implicitWidth + 14
                        implicitHeight: 26
                        radius: Theme.radiusSm
                        color: mirArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: mirLabel
                            anchors.centerIn: parent
                            text: "Mirror"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.text
                        }

                        MouseArea {
                            id: mirArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.presetMirrorAll()
                        }
                    }

                    // Single-monitor preset
                    Rectangle {
                        visible: root.drafts.length >= 2 && root.selectedDraft !== null
                        implicitWidth: onlyLabel.implicitWidth + 14
                        implicitHeight: 26
                        radius: Theme.radiusSm
                        color: onlyArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: onlyLabel
                            anchors.centerIn: parent
                            text: "Only " + (root.selectedDraft ? root.selectedDraft.name : "")
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.text
                        }

                        MouseArea {
                            id: onlyArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.presetOnlySelected()
                        }
                    }

                    // Refresh button
                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: Theme.radiusSm
                        color: refArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: Theme.textMuted
                        }

                        MouseArea {
                            id: refArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.pendingResync = true;
                                MonitorService.refresh();
                            }
                        }
                    }

                    // Close button
                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: Theme.radiusSm
                        color: closeArea.containsMouse ? Theme.dangerBg : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: closeArea.containsMouse ? Theme.danger : Theme.textMuted
                        }

                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.closeAll()
                        }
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

                    Rectangle {
                        implicitWidth: revNowLbl.implicitWidth + 16
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: revNowArea.containsMouse ? Theme.dangerBg : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.danger

                        Text {
                            id: revNowLbl
                            anchors.centerIn: parent
                            text: "Revert"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: Theme.danger
                        }

                        MouseArea {
                            id: revNowArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.pendingResync = true;
                                MonitorService.revert();
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: keepLbl.implicitWidth + 18
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: Theme.accent
                        opacity: keepArea.containsMouse ? 0.9 : 1.0

                        Text {
                            id: keepLbl
                            anchors.centerIn: parent
                            text: "Keep"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.accentText
                        }

                        MouseArea {
                            id: keepArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MonitorService.keepChanges()
                        }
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

                // Subtle dot grid background
                Canvas {
                    id: dotGrid
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.fillStyle = Theme.border;
                        const step = 22;
                        for (let x = step; x < width; x += step) {
                            for (let y = step; y < height; y += step) {
                                ctx.fillRect(x, y, 1.5, 1.5);
                            }
                        }
                    }
                    Connections {
                        target: Theme
                        function onBorderChanged() { dotGrid.requestPaint(); }
                    }
                }

                // Vertical magnetic snap guide line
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

                // Horizontal magnetic snap guide line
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

                // Dragging coordinate HUD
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

                // Spatial monitor tiles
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

                        // Focused indicator dot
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

                // Mirrored & Disabled monitor pills (bottom bar inside canvas so they remain selectable)
                Row {
                    visible: root.mirroredDrafts.length > 0 || root.disabledDrafts.length > 0
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    spacing: 6
                    z: 20

                    Repeater {
                        model: root.mirroredDrafts
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isSel: root.selectedName === modelData.name
                            implicitWidth: mirPillText.implicitWidth + 16
                            implicitHeight: 24
                            radius: Theme.radiusSm
                            color: isSel ? Theme.accentBg : Theme.surface
                            border.width: 1
                            border.color: isSel ? Theme.accent : Theme.border

                            Text {
                                id: mirPillText
                                anchors.centerIn: parent
                                text: "󰍺 " + modelData.name + " → " + modelData.mirror
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: isSel ? Theme.accent : Theme.text
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedName = modelData.name
                            }
                        }
                    }

                    Repeater {
                        model: root.disabledDrafts
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isSel: root.selectedName === modelData.name
                            implicitWidth: disPillText.implicitWidth + 16
                            implicitHeight: 24
                            radius: Theme.radiusSm
                            color: isSel ? Theme.dangerBg : Theme.surface
                            border.width: 1
                            border.color: isSel ? Theme.danger : Theme.border

                            Text {
                                id: disPillText
                                anchors.centerIn: parent
                                text: "󰶐 " + modelData.name + " (off)"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: isSel ? Theme.danger : Theme.textDim
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedName = modelData.name
                            }
                        }
                    }
                }

                // Drag hint in bottom-right corner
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

            // === TAB SWITCHER (Display Settings | Workspaces) ===
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "display", label: "Display Settings", icon: "󰒓" },
                        { id: "workspaces", label: "Workspaces", icon: "󰖯" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: root.activeTab === modelData.id
                        implicitWidth: tabRow.implicitWidth + 20
                        implicitHeight: 28
                        radius: Theme.radiusSm
                        color: active ? Theme.accentBg : (tabArea.containsMouse ? Theme.surfaceHover : "transparent")
                        border.width: active ? 1 : 0
                        border.color: Theme.accent

                        Row {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: modelData.icon
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                color: active ? Theme.accent : Theme.textMuted
                            }

                            Text {
                                text: modelData.label
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.weight: active ? Font.Medium : Font.Normal
                                color: active ? Theme.accent : Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: tabArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.modeDropdownOpen = false;
                                root.activeTab = modelData.id;
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Selected monitor quick pill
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

                            // Enable toggle
                            Rectangle {
                                implicitWidth: enRow.implicitWidth + 16
                                implicitHeight: 30
                                radius: Theme.radiusSm
                                color: inspectorCol.d && inspectorCol.d.enabled ? Theme.accentBg : Theme.surfaceAlt
                                border.width: 1
                                border.color: inspectorCol.d && inspectorCol.d.enabled ? Theme.accent : Theme.border
                                opacity: inspectorCol.canDisable ? 1.0 : 0.6

                                Row {
                                    id: enRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: inspectorCol.d && inspectorCol.d.enabled ? "󰄬" : "󰶐"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 13
                                        color: inspectorCol.d && inspectorCol.d.enabled ? Theme.accent : Theme.textMuted
                                    }

                                    Text {
                                        text: inspectorCol.d && inspectorCol.d.enabled ? "Enabled" : "Disabled"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: inspectorCol.d && inspectorCol.d.enabled ? Theme.accent : Theme.textMuted
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: inspectorCol.canDisable
                                    cursorShape: inspectorCol.canDisable ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                                    onClicked: {
                                        if (!inspectorCol.d)
                                            return;
                                        root.updateDraft(inspectorCol.d.name, { enabled: !inspectorCol.d.enabled });
                                    }
                                }
                            }

                            // Mirror target selector (when >= 2 monitors and enabled)
                            RowLayout {
                                visible: root.drafts.length >= 2 && inspectorCol.d && inspectorCol.d.enabled
                                spacing: 6

                                Text {
                                    text: "Mirror:"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    color: Theme.textMuted
                                }

                                Rectangle {
                                    implicitWidth: extPillLbl.implicitWidth + 14
                                    implicitHeight: 28
                                    radius: Theme.radiusSm
                                    color: !inspectorCol.isMirroring ? Theme.accentBg : Theme.surfaceAlt
                                    border.width: 1
                                    border.color: !inspectorCol.isMirroring ? Theme.accent : Theme.border

                                    Text {
                                        id: extPillLbl
                                        anchors.centerIn: parent
                                        text: "Off (Extend)"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        color: !inspectorCol.isMirroring ? Theme.accent : Theme.textMuted
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.updateDraft(inspectorCol.d.name, { mirror: "" })
                                    }
                                }

                                Repeater {
                                    model: {
                                        const out = [];
                                        if (!inspectorCol.d)
                                            return out;
                                        for (let i = 0; i < root.drafts.length; i++) {
                                            const o = root.drafts[i];
                                            if (o.name !== inspectorCol.d.name && o.enabled && (!o.mirror || o.mirror.length === 0))
                                                out.push(o.name);
                                        }
                                        return out;
                                    }

                                    delegate: Rectangle {
                                        required property string modelData
                                        readonly property bool active: inspectorCol.d && inspectorCol.d.mirror === modelData
                                        implicitWidth: mTgtLbl.implicitWidth + 14
                                        implicitHeight: 28
                                        radius: Theme.radiusSm
                                        color: active ? Theme.accentBg : Theme.surfaceAlt
                                        border.width: 1
                                        border.color: active ? Theme.accent : Theme.border

                                        Text {
                                            id: mTgtLbl
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: active ? Theme.accent : Theme.textMuted
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.updateDraft(inspectorCol.d.name, { mirror: modelData })
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        // Notice when disabled or mirroring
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

                        // Row 2: Mode selector + Scale controls (only when enabled & extending)
                        RowLayout {
                            visible: inspectorCol.d && inspectorCol.d.enabled && !inspectorCol.isMirroring
                            Layout.fillWidth: true
                            spacing: 14

                            // Resolution & Refresh dropdown trigger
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
                                    id: modeTrigger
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

                            // Scale presets + fine +/- stepper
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

                                        delegate: Rectangle {
                                            required property real modelData
                                            readonly property bool active: inspectorCol.d
                                                && Math.abs(inspectorCol.d.scale - modelData) < 0.01
                                            implicitWidth: 42
                                            implicitHeight: 30
                                            radius: Theme.radiusSm
                                            color: active ? Theme.accentBg : Theme.surfaceAlt
                                            border.width: 1
                                            border.color: active ? Theme.accent : Theme.border

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData + "×"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                color: active ? Theme.accent : Theme.text
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.updateDraft(inspectorCol.d.name, { scale: modelData })
                                            }
                                        }
                                    }

                                    // Fine -0.05
                                    Rectangle {
                                        implicitWidth: 28
                                        implicitHeight: 30
                                        radius: Theme.radiusSm
                                        color: sMinusArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                                        border.width: 1
                                        border.color: Theme.border

                                        Text {
                                            anchors.centerIn: parent
                                            text: "−"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 13
                                            color: Theme.text
                                        }

                                        MouseArea {
                                            id: sMinusArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                const next = Math.max(0.5, Math.round(((inspectorCol.d.scale || 1) - 0.05) * 100) / 100);
                                                root.updateDraft(inspectorCol.d.name, { scale: next });
                                            }
                                        }
                                    }

                                    // Fine +0.05
                                    Rectangle {
                                        implicitWidth: 28
                                        implicitHeight: 30
                                        radius: Theme.radiusSm
                                        color: sPlusArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                                        border.width: 1
                                        border.color: Theme.border

                                        Text {
                                            anchors.centerIn: parent
                                            text: "+"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 13
                                            color: Theme.text
                                        }

                                        MouseArea {
                                            id: sPlusArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                const next = Math.min(3.0, Math.round(((inspectorCol.d.scale || 1) + 0.05) * 100) / 100);
                                                root.updateDraft(inspectorCol.d.name, { scale: next });
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Inline expandable mode list (avoids z-order / clipping issues with popups)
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
                                model: {
                                    if (!inspectorCol.d)
                                        return [];
                                    return ["preferred", "highres", "highrr"].concat(inspectorCol.d.modes || []);
                                }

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

                        // Row 3: Rotation + VRR + Fine X/Y position
                        RowLayout {
                            visible: inspectorCol.d && inspectorCol.d.enabled && !inspectorCol.isMirroring
                            Layout.fillWidth: true
                            spacing: 14

                            // Rotation (0, 90, 180, 270)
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

                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: inspectorCol.d && (inspectorCol.d.transform % 4) === modelData.val
                                            implicitWidth: 42
                                            implicitHeight: 28
                                            radius: Theme.radiusSm
                                            color: active ? Theme.accentBg : Theme.surfaceAlt
                                            border.width: 1
                                            border.color: active ? Theme.accent : Theme.border

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.lbl
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                color: active ? Theme.accent : Theme.text
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.updateDraft(inspectorCol.d.name, { transform: modelData.val })
                                            }
                                        }
                                    }
                                }
                            }

                            // VRR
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

                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: inspectorCol.d && inspectorCol.d.vrr === modelData.val
                                            implicitWidth: vrrLbl.implicitWidth + 14
                                            implicitHeight: 28
                                            radius: Theme.radiusSm
                                            color: active ? Theme.accentBg : Theme.surfaceAlt
                                            border.width: 1
                                            border.color: active ? Theme.accent : Theme.border

                                            Text {
                                                id: vrrLbl
                                                anchors.centerIn: parent
                                                text: modelData.lbl
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                color: active ? Theme.accent : Theme.text
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.updateDraft(inspectorCol.d.name, { vrr: modelData.val })
                                            }
                                        }
                                    }
                                }
                            }

                            // Fine X / Y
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

                                    Rectangle {
                                        implicitWidth: 90
                                        implicitHeight: 28
                                        radius: Theme.radiusSm
                                        color: Theme.surfaceAlt
                                        border.width: 1
                                        border.color: posXInput.activeFocus ? Theme.accent : Theme.border

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 6
                                            spacing: 5

                                            Text {
                                                text: "X"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: posXInput.activeFocus ? Theme.accent : Theme.textDim
                                            }

                                            TextInput {
                                                id: posXInput
                                                Layout.fillWidth: true
                                                verticalAlignment: Text.AlignVCenter
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                color: Theme.text
                                                selectByMouse: true
                                                onTextEdited: {
                                                    if (/^-?\d+$/.test(text.trim()) && inspectorCol.d) {
                                                        const v = parseInt(text.trim(), 10);
                                                        if (!isNaN(v))
                                                            root.updateDraft(inspectorCol.d.name, { x: v });
                                                    }
                                                }
                                                onEditingFinished: {
                                                    const v = parseInt(text.trim(), 10);
                                                    if (!isNaN(v) && inspectorCol.d) {
                                                        root.updateDraft(inspectorCol.d.name, { x: v });
                                                    } else if (inspectorCol.d) {
                                                        text = String(inspectorCol.d.x);
                                                    }
                                                }
                                            }
                                        }

                                        Binding {
                                            target: posXInput
                                            property: "text"
                                            value: inspectorCol.d ? String(inspectorCol.d.x) : "0"
                                            when: !posXInput.activeFocus
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: 90
                                        implicitHeight: 28
                                        radius: Theme.radiusSm
                                        color: Theme.surfaceAlt
                                        border.width: 1
                                        border.color: posYInput.activeFocus ? Theme.accent : Theme.border

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 6
                                            spacing: 5

                                            Text {
                                                text: "Y"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: posYInput.activeFocus ? Theme.accent : Theme.textDim
                                            }

                                            TextInput {
                                                id: posYInput
                                                Layout.fillWidth: true
                                                verticalAlignment: Text.AlignVCenter
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                color: Theme.text
                                                selectByMouse: true
                                                onTextEdited: {
                                                    if (/^-?\d+$/.test(text.trim()) && inspectorCol.d) {
                                                        const v = parseInt(text.trim(), 10);
                                                        if (!isNaN(v))
                                                            root.updateDraft(inspectorCol.d.name, { y: v });
                                                    }
                                                }
                                                onEditingFinished: {
                                                    const v = parseInt(text.trim(), 10);
                                                    if (!isNaN(v) && inspectorCol.d) {
                                                        root.updateDraft(inspectorCol.d.name, { y: v });
                                                    } else if (inspectorCol.d) {
                                                        text = String(inspectorCol.d.y);
                                                    }
                                                }
                                            }
                                        }

                                        Binding {
                                            target: posYInput
                                            property: "text"
                                            value: inspectorCol.d ? String(inspectorCol.d.y) : "0"
                                            when: !posYInput.activeFocus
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
                            model: {
                                const out = [];
                                for (let i = 0; i < MonitorService.monitors.length; i++) {
                                    if (!MonitorService.monitors[i].disabled)
                                        out.push(MonitorService.monitors[i]);
                                }
                                return out;
                            }

                            delegate: Rectangle {
                                id: wsColCard
                                required property var modelData
                                readonly property string monName: modelData.name
                                readonly property var monWorkspaces: {
                                    const out = [];
                                    for (let i = 0; i < MonitorService.workspaces.length; i++) {
                                        if (MonitorService.workspaces[i].monitor === monName)
                                            out.push(MonitorService.workspaces[i]);
                                    }
                                    return out;
                                }
                                readonly property var otherMonitors: {
                                    const out = [];
                                    for (let i = 0; i < MonitorService.monitors.length; i++) {
                                        const m = MonitorService.monitors[i];
                                        if (!m.disabled && m.name !== monName)
                                            out.push(m.name);
                                    }
                                    return out;
                                }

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

                                        // "Move all here" button
                                        Rectangle {
                                            visible: wsColCard.otherMonitors.length > 0
                                            implicitWidth: moveAllLbl.implicitWidth + 12
                                            implicitHeight: 22
                                            radius: Theme.radiusSm
                                            color: moveAllArea.containsMouse ? Theme.accentBg : Theme.surface
                                            border.width: 1
                                            border.color: moveAllArea.containsMouse ? Theme.accent : Theme.border

                                            Text {
                                                id: moveAllLbl
                                                anchors.centerIn: parent
                                                text: "Move all here"
                                                font.family: Theme.fontSans
                                                font.pixelSize: 10
                                                color: moveAllArea.containsMouse ? Theme.accent : Theme.textMuted
                                            }

                                            MouseArea {
                                                id: moveAllArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: MonitorService.moveAllWorkspacesTo(wsColCard.monName)
                                            }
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
                                                cursorShape: root.dragWsId === wsItem.modelData.id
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
                                                    const pt = mapToItem(modalCard, mouse.x, mouse.y);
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

                                                    delegate: Rectangle {
                                                        required property string modelData
                                                        readonly property string targetMon: modelData
                                                        implicitWidth: mvBtnLbl.implicitWidth + 10
                                                        implicitHeight: 20
                                                        radius: 4
                                                        color: mvBtnArea.containsMouse ? Theme.accentBg : Theme.surfaceAlt
                                                        border.width: 1
                                                        border.color: mvBtnArea.containsMouse ? Theme.accent : Theme.border

                                                        Text {
                                                            id: mvBtnLbl
                                                            anchors.centerIn: parent
                                                            text: "→ " + targetMon
                                                            font.family: Theme.fontMono
                                                            font.pixelSize: 10
                                                            color: mvBtnArea.containsMouse ? Theme.accent : Theme.textMuted
                                                        }

                                                        MouseArea {
                                                            id: mvBtnArea
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: MonitorService.moveWorkspace(wsItem.modelData.id, targetMon)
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

                // Status / error line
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

                // Revert button
                Rectangle {
                    visible: MonitorService.hasSnapshot && !MonitorService.confirmPending
                    implicitWidth: revLbl.implicitWidth + 16
                    implicitHeight: 30
                    radius: Theme.radiusSm
                    color: revArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        id: revLbl
                        anchors.centerIn: parent
                        text: "󰕌 Revert"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: Theme.text
                    }

                    MouseArea {
                        id: revArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.pendingResync = true;
                            MonitorService.revert();
                        }
                    }
                }

                // Copy Lua button
                Rectangle {
                    implicitWidth: copyLbl.implicitWidth + 16
                    implicitHeight: 30
                    radius: Theme.radiusSm
                    color: copyArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        id: copyLbl
                        anchors.centerIn: parent
                        text: "Copy Lua"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: Theme.text
                    }

                    MouseArea {
                        id: copyArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MonitorService.copyLua(root.drafts)
                    }
                }

                // Clear saved file (only visible when monitors-plugin.lua exists)
                Rectangle {
                    visible: MonitorService.hasSavedConfig
                    implicitWidth: clearLbl.implicitWidth + 14
                    implicitHeight: 30
                    radius: Theme.radiusSm
                    color: clearArea.containsMouse ? Theme.dangerBg : Theme.surfaceAlt
                    border.width: 1
                    border.color: clearArea.containsMouse ? Theme.danger : Theme.border

                    Text {
                        id: clearLbl
                        anchors.centerIn: parent
                        text: "󰆴 Clear Saved"
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: clearArea.containsMouse ? Theme.danger : Theme.textMuted
                    }

                    MouseArea {
                        id: clearArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MonitorService.clearSavedConfig()
                    }
                }

                // Save to Disk button
                Rectangle {
                    implicitWidth: saveLbl.implicitWidth + 16
                    implicitHeight: 30
                    radius: Theme.radiusSm
                    color: saveArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        id: saveLbl
                        anchors.centerIn: parent
                        text: "󰆓 Save"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: Theme.text
                    }

                    MouseArea {
                        id: saveArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MonitorService.saveToDisk(root.drafts)
                    }
                }

                // Apply (Runtime) primary button
                Rectangle {
                    implicitWidth: applyLbl.implicitWidth + 24
                    implicitHeight: 30
                    radius: Theme.radiusSm
                    color: Theme.accent
                    opacity: MonitorService.busy ? 0.5 : (applyArea.containsMouse ? 0.9 : 1.0)

                    Text {
                        id: applyLbl
                        anchors.centerIn: parent
                        text: MonitorService.busy ? "Applying…" : "Apply"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.accentText
                    }

                    MouseArea {
                        id: applyArea
                        anchors.fill: parent
                        enabled: !MonitorService.busy
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.pendingResync = true;
                            MonitorService.applyDrafts(root.drafts);
                        }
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

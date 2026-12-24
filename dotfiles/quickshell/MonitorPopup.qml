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
    }

    function updateDraft(name, patch) {
        drafts = drafts.map(d => d.name === name ? Object.assign({}, d, patch) : d);
    }

    function presetExtend() {
        let cursorX = 0;
        drafts = drafts.map(d => {
            const copy = Object.assign({}, d, { enabled: true, mirror: "", x: cursorX, y: 0 });
            cursorX += logicalSize(copy).w;
            return copy;
        });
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
    }

    Component.onCompleted: {
        pendingResync = true;
        MonitorService.refresh(true);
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
                    font.family: Theme.fontSans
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
                            MonitorService.refresh(true);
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
            MonitorCanvas {
                Layout.fillWidth: true
                Layout.preferredHeight: 230
                Layout.minimumHeight: 190
                drafts: root.drafts
                spatialDrafts: root.spatialDrafts
                mirroredDrafts: root.mirroredDrafts
                disabledDrafts: root.disabledDrafts
                selectedName: root.selectedName
                logicalSizeFn: root.logicalSize
                onInteractionStarted: root.modeDropdownOpen = false
                onMonitorSelected: name => root.selectedName = name
                onPositionCommitted: (name, x, y) => root.updateDraft(name, { x: x, y: y })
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
                    font.family: Theme.fontSans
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

                MonitorSettingsTab {
                    visible: root.activeTab === "display" && root.selectedDraft !== null
                    anchors.fill: parent
                    drafts: root.drafts
                    selectedDraft: root.selectedDraft
                    enabledDraftCount: root.enabledDraftCount
                    isMirroring: root.selectedDraft ? root.isEffectiveMirror(root.selectedDraft) : false
                    modeDropdownOpen: root.modeDropdownOpen
                    onUpdateDraft: (name, patch) => root.updateDraft(name, patch)
                    onToggleModeDropdown: root.modeDropdownOpen = !root.modeDropdownOpen
                    onCloseModeDropdown: root.modeDropdownOpen = false
                }

                MonitorWorkspacesTab {
                    visible: root.activeTab === "workspaces"
                    anchors.fill: parent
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
    }
}

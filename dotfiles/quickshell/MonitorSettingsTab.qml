import QtQuick
import QtQuick.Layouts

Flickable {
    id: settingsTab

    property var drafts: []
    property var selectedDraft: null
    property int enabledDraftCount: 0
    property bool isMirroring: false
    property bool modeDropdownOpen: false

    signal updateDraft(string name, var patch)
    signal toggleModeDropdown()
    signal closeModeDropdown()

    contentHeight: inspectorCol.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: inspectorCol
        width: parent.width
        spacing: 10

        readonly property var d: settingsTab.selectedDraft
        readonly property string selectedName: d ? d.name : ""
        readonly property bool isMirroring: settingsTab.isMirroring
        readonly property bool canDisable: d ? (!d.enabled || settingsTab.enabledDraftCount > 1) : false
        readonly property var draftRes: MonitorService.resolveDraftResolution(d)
        readonly property var presetScales: {
            if (!d)
                return [1];
            const valid = MonitorService.validScalesFor(draftRes.w, draftRes.h, 1.0, 2.5);
            const preferred = [1, 1.2, 1.25, 1.333333, 1.5, 1.6, 1.666667, 2, 2.5];
            const picked = valid.filter(s => preferred.some(p => Math.abs(s - p) < 0.0005));
            const result = picked.length > 0 ? picked : valid;
            return result.slice(0, 6);
        }
        readonly property var scaleCheck: MonitorService.evaluateScaleInput(
            scaleInput.text,
            draftRes.w,
            draftRes.h
        )
        readonly property int _rawLogicalW: d ? Math.round(draftRes.w / Math.max(0.5, Number(d.scale) || 1)) : 0
        readonly property int _rawLogicalH: d ? Math.round(draftRes.h / Math.max(0.5, Number(d.scale) || 1)) : 0
        readonly property bool _isRotated: d ? ((d.transform % 4) === 1 || (d.transform % 4) === 3) : false
        readonly property int logicalW: _isRotated ? _rawLogicalH : _rawLogicalW
        readonly property int logicalH: _isRotated ? _rawLogicalW : _rawLogicalH

        onSelectedNameChanged: scaleInput.focus = false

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
                        settingsTab.updateDraft(inspectorCol.d.name, { enabled: !inspectorCol.d.enabled });
                }
            }

            RowLayout {
                visible: settingsTab.drafts.length >= 2 && inspectorCol.d && inspectorCol.d.enabled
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
                    onClicked: {
                        if (inspectorCol.d)
                            settingsTab.updateDraft(inspectorCol.d.name, { mirror: "" });
                    }
                }

                Repeater {
                    model: {
                        if (!inspectorCol.d)
                            return [];
                        return settingsTab.drafts
                            .filter(o => o.name !== inspectorCol.d.name && o.enabled && (!o.mirror || o.mirror.length === 0))
                            .map(o => o.name);
                    }

                    delegate: ActionChip {
                        required property string modelData
                        text: modelData
                        active: inspectorCol.d && inspectorCol.d.mirror === modelData
                        mutedText: !(inspectorCol.d && inspectorCol.d.mirror === modelData)
                        onClicked: {
                            if (inspectorCol.d)
                                settingsTab.updateDraft(inspectorCol.d.name, { mirror: modelData });
                        }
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
                    border.color: settingsTab.modeDropdownOpen ? Theme.accent : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8

                        Text {
                            Layout.fillWidth: true
                            text: inspectorCol.d ? inspectorCol.d.mode : "preferred"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.text
                            elide: Text.ElideRight
                        }

                        Text {
                            text: settingsTab.modeDropdownOpen ? "󰅃" : "󰅀"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: Theme.textMuted
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: settingsTab.toggleModeDropdown()
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Scale (" + (inspectorCol.d ? MonitorService.formatScaleLabel(inspectorCol.d.scale) : "1") + "× → " + inspectorCol.logicalW + "×" + inspectorCol.logicalH + ")"
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }

                    Text {
                        visible: !inspectorCol.scaleCheck.valid && scaleInput.text.length > 0
                        text: inspectorCol.scaleCheck.error || "Invalid scale"
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                        color: Theme.danger
                    }
                }

                RowLayout {
                    spacing: 5

                    Repeater {
                        model: inspectorCol.presetScales

                        delegate: ActionChip {
                            required property real modelData
                            text: MonitorService.formatScaleLabel(modelData) + "×"
                            chipHeight: 30
                            padX: 16
                            active: inspectorCol.d && Math.abs(inspectorCol.d.scale - modelData) < 0.001
                            onClicked: {
                                if (inspectorCol.d) {
                                    settingsTab.updateDraft(inspectorCol.d.name, { scale: modelData });
                                    scaleInput.focus = false;
                                }
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: 74
                        implicitHeight: 30
                        radius: Theme.radiusSm
                        color: Theme.surfaceAlt
                        border.width: 1
                        border.color: !inspectorCol.scaleCheck.valid
                            ? Theme.danger
                            : (scaleInput.activeFocus ? Theme.accent : Theme.border)

                        TextInput {
                            id: scaleInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.text
                            selectByMouse: true
                            onAccepted: {
                                if (inspectorCol.d && inspectorCol.scaleCheck.valid) {
                                    settingsTab.updateDraft(inspectorCol.d.name, { scale: inspectorCol.scaleCheck.scale });
                                    focus = false;
                                }
                            }
                        }

                        Binding {
                            target: scaleInput
                            property: "text"
                            value: inspectorCol.d ? MonitorService.formatScale(inspectorCol.d.scale) : "1"
                            when: !scaleInput.activeFocus
                        }
                    }

                    ActionChip {
                        text: inspectorCol.scaleCheck.valid ? "󰄬" : "󰅖"
                        mono: true
                        fontSize: 13
                        chipHeight: 30
                        implicitWidth: 30
                        variant: inspectorCol.scaleCheck.valid ? "default" : "danger"
                        enabled: inspectorCol.scaleCheck.valid && inspectorCol.d !== null
                        onClicked: {
                            if (inspectorCol.d && inspectorCol.scaleCheck.valid) {
                                settingsTab.updateDraft(inspectorCol.d.name, { scale: inspectorCol.scaleCheck.scale });
                                scaleInput.focus = false;
                            }
                        }
                    }
                }
            }
        }

        // Inline expandable mode list
        Rectangle {
            visible: settingsTab.modeDropdownOpen && inspectorCol.d && inspectorCol.d.enabled && !inspectorCol.isMirroring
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
                model: settingsTab.modeDropdownOpen && inspectorCol.d
                    ? ["preferred", "highres", "highrr"].concat(inspectorCol.d.modes || [])
                    : []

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
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: isCur ? Theme.accent : Theme.text
                    }

                    MouseArea {
                        id: mItemArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorCol.d) {
                                const nextDraft = Object.assign({}, inspectorCol.d, { mode: modelData });
                                const nextRes = MonitorService.resolveDraftResolution(nextDraft);
                                const snappedScale = MonitorService.snapToValidScale(inspectorCol.d.scale, nextRes.w, nextRes.h, 0.5, 3.0);
                                settingsTab.updateDraft(inspectorCol.d.name, { mode: modelData, scale: snappedScale });
                            }
                            settingsTab.closeModeDropdown();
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
                            implicitWidth: 42
                            active: inspectorCol.d && (inspectorCol.d.transform % 4) === modelData.val
                            onClicked: {
                                if (inspectorCol.d)
                                    settingsTab.updateDraft(inspectorCol.d.name, { transform: modelData.val });
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                visible: !!(inspectorCol.d && inspectorCol.d.vrrCapable)
                spacing: 4

                Text {
                    text: "Adaptive Sync (VRR)"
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
                            onClicked: {
                                if (inspectorCol.d)
                                    settingsTab.updateDraft(inspectorCol.d.name, { vrr: modelData.val });
                            }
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
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: coordInput.activeFocus ? Theme.accent : Theme.textDim
                                }

                                TextInput {
                                    id: coordInput
                                    Layout.fillWidth: true
                                    verticalAlignment: Text.AlignVCenter
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    color: Theme.text
                                    selectByMouse: true
                                    onTextEdited: {
                                        if (/^-?\d+$/.test(text.trim()) && inspectorCol.d) {
                                            const patch = {};
                                            patch[axis] = parseInt(text.trim(), 10);
                                            settingsTab.updateDraft(inspectorCol.d.name, patch);
                                        }
                                    }
                                    onEditingFinished: {
                                        const v = parseInt(text.trim(), 10);
                                        if (!isNaN(v) && inspectorCol.d) {
                                            const patch = {};
                                            patch[axis] = v;
                                            settingsTab.updateDraft(inspectorCol.d.name, patch);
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

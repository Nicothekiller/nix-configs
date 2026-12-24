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
        readonly property bool isMirroring: settingsTab.isMirroring
        readonly property bool canDisable: d ? (!d.enabled || settingsTab.enabledDraftCount > 1) : false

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
                        mono: true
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
                            font.family: Theme.fontMono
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
                            onClicked: {
                                if (inspectorCol.d)
                                    settingsTab.updateDraft(inspectorCol.d.name, { scale: modelData });
                            }
                        }
                    }

                    ActionChip {
                        text: "−"
                        mono: true
                        fontSize: 13
                        chipHeight: 30
                        implicitWidth: 28
                        onClicked: {
                            if (!inspectorCol.d)
                                return;
                            const next = Math.max(0.5, Math.round(((inspectorCol.d.scale || 1) - 0.05) * 100) / 100);
                            settingsTab.updateDraft(inspectorCol.d.name, { scale: next });
                        }
                    }

                    ActionChip {
                        text: "+"
                        mono: true
                        fontSize: 13
                        chipHeight: 30
                        implicitWidth: 28
                        onClicked: {
                            if (!inspectorCol.d)
                                return;
                            const next = Math.min(3.0, Math.round(((inspectorCol.d.scale || 1) + 0.05) * 100) / 100);
                            settingsTab.updateDraft(inspectorCol.d.name, { scale: next });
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
                            if (inspectorCol.d)
                                settingsTab.updateDraft(inspectorCol.d.name, { mode: modelData });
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
                            mono: true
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

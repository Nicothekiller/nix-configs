import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

ShellPopup {
    id: root

    popupId: "battery"
    placement: "right"
    cardWidth: 330

    readonly property var bat: SystemState.batDevice
    readonly property bool hasBattery: SystemState.hasBattery
    readonly property int pct: SystemState.batPercent
    readonly property bool charging: SystemState.batCharging
    readonly property bool full: SystemState.batFull
    readonly property bool pluggedNotCharging: SystemState.batPluggedNotCharging

    readonly property color statusColor: {
        if (charging || full)
            return Theme.ok;
        if (pluggedNotCharging)
            return Theme.accent;
        if (pct <= 15)
            return Theme.danger;
        if (pct <= 30)
            return Theme.warn;
        return Theme.accent;
    }

    function formatDuration(seconds) {
        if (!seconds || seconds <= 0)
            return "";
        const mins = Math.round(seconds / 60);
        const h = Math.floor(mins / 60);
        const m = mins % 60;
        return h > 0 ? (h + "h " + m + "m") : (m + "m");
    }

    function stateLabel() {
        if (!hasBattery)
            return "No battery detected";
        if (full)
            return "Fully charged";
        if (charging) {
            const t = formatDuration(bat.timeToFull);
            return t ? ("Charging • " + t + " until full") : "Charging";
        }
        if (pluggedNotCharging)
            return "Plugged in • Not charging";
        if (bat.state === UPowerDeviceState.Discharging) {
            const t = formatDuration(bat.timeToEmpty);
            return t ? ("Discharging • " + t + " left") : "Discharging";
        }
        return UPowerDeviceState.toString(bat.state);
    }

    ColumnLayout {
        width: parent.width
        spacing: 12

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "Power & Battery"
                font.family: Theme.fontSans
                font.pixelSize: 13
                font.bold: true
                color: Theme.text
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: root.hasBattery
                text: root.pct + "%"
                font.family: Theme.fontSans
                font.pixelSize: 13
                font.bold: true
                color: root.statusColor
            }
        }

        Rectangle {
            visible: root.hasBattery
            Layout.fillWidth: true
            implicitHeight: infoCol.implicitHeight + 20
            radius: Theme.radiusSm
            color: Theme.surfaceAlt
            border.width: 1
            border.color: Theme.borderSubtle

            ColumnLayout {
                id: infoCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 8
                    radius: 4
                    color: Theme.bgSolid

                    Rectangle {
                        width: Math.max(0, Math.min(1, root.pct / 100)) * parent.width
                        height: parent.height
                        radius: 4
                        color: root.statusColor
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.stateLabel()
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.textMuted
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: (root.bat && root.bat.changeRate >= 0.1) || (root.bat && root.bat.healthSupported)

                    Text {
                        visible: root.bat && root.bat.changeRate >= 0.1
                        text: root.bat.changeRate.toFixed(1) + " W"
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                        color: Theme.textDim
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: root.bat && root.bat.healthSupported
                        text: "Health " + Math.round(root.bat.healthPercentage) + "%"
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                        color: Theme.textDim
                    }
                }
            }
        }

        // Power Profile (power-profiles-daemon)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "Power Profile"
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Theme.textMuted
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: SystemState.powerProfileLabel(SystemState.powerProfile)
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    color: {
                        if (SystemState.powerProfile === PowerProfile.Performance)
                            return Theme.warn;
                        if (SystemState.powerProfile === PowerProfile.PowerSaver)
                            return Theme.ok;
                        return Theme.accent;
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                ActionChip {
                    Layout.fillWidth: true
                    text: "󰌪 Saver"
                    fontSize: 11
                    padX: 10
                    active: SystemState.powerProfile === PowerProfile.PowerSaver
                    mutedText: SystemState.powerProfile !== PowerProfile.PowerSaver
                    onClicked: SystemState.setPowerProfile(PowerProfile.PowerSaver)
                }

                ActionChip {
                    Layout.fillWidth: true
                    text: "󰾅 Balanced"
                    fontSize: 11
                    padX: 10
                    active: SystemState.powerProfile === PowerProfile.Balanced
                    mutedText: SystemState.powerProfile !== PowerProfile.Balanced
                    onClicked: SystemState.setPowerProfile(PowerProfile.Balanced)
                }

                ActionChip {
                    visible: SystemState.hasPerformanceProfile
                    Layout.fillWidth: true
                    text: "󰓅 Perf"
                    fontSize: 11
                    padX: 10
                    active: SystemState.powerProfile === PowerProfile.Performance
                    mutedText: SystemState.powerProfile !== PowerProfile.Performance
                    onClicked: SystemState.setPowerProfile(PowerProfile.Performance)
                }
            }

            Rectangle {
                visible: SystemState.powerDegradationReason !== PerformanceDegradationReason.None
                Layout.fillWidth: true
                implicitHeight: degradeText.implicitHeight + 10
                radius: Theme.radiusSm
                color: Theme.surfaceAlt
                border.width: 1
                border.color: Theme.warn

                Text {
                    id: degradeText
                    anchors.fill: parent
                    anchors.margins: 5
                    text: SystemState.degradationLabel(SystemState.powerDegradationReason)
                    wrapMode: Text.Wrap
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    color: Theme.warn
                }
            }

            Text {
                visible: SystemState.powerHolds && SystemState.powerHolds.length > 0
                Layout.fillWidth: true
                text: {
                    if (!SystemState.powerHolds || SystemState.powerHolds.length === 0)
                        return "";
                    const h = SystemState.powerHolds[0];
                    const app = h.applicationId || "Application";
                    const reason = h.reason ? (" — " + h.reason) : "";
                    return "Held by " + app + reason;
                }
                elide: Text.ElideRight
                font.family: Theme.fontSans
                font.pixelSize: 10
                color: Theme.textDim
            }
        }

        // Keep Awake / Idle Inhibit toggle
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 44
            radius: Theme.radiusSm
            color: ShellState.idleInhibited
                ? Theme.accentBg
                : (inhibitArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
            border.width: 1
            border.color: ShellState.idleInhibited ? Theme.accent : Theme.border

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 10

                Text {
                    text: ShellState.idleInhibited ? "󰅶" : "󰌾"
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    color: ShellState.idleInhibited ? Theme.accent : Theme.textMuted
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: ShellState.idleInhibited ? "Keep Awake Active" : "Prevent Idle Lock"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: ShellState.idleInhibited ? Theme.accent : Theme.text
                    }

                    Text {
                        text: ShellState.idleInhibited
                            ? "Screen will stay awake while idle"
                            : "Auto-locks after 5 min idle"
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                        color: Theme.textMuted
                    }
                }

                Rectangle {
                    implicitWidth: 34
                    implicitHeight: 18
                    radius: 9
                    color: ShellState.idleInhibited ? Theme.accent : Theme.border

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        y: 2
                        x: ShellState.idleInhibited ? parent.width - width - 2 : 2
                        color: ShellState.idleInhibited ? Theme.accentText : Theme.textMuted

                        Behavior on x {
                            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }

            MouseArea {
                id: inhibitArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.toggleIdleInhibit()
            }
        }
    }
}

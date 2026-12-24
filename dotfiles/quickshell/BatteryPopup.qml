import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower

PanelWindow {
    id: root

    visible: ShellState.activePopup === "battery"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-popup"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    readonly property var bat: UPower.displayDevice
    readonly property bool hasBattery: bat && bat.ready && bat.isLaptopBattery && bat.isPresent
    readonly property int pct: hasBattery ? Math.round(bat.percentage * 100) : 0
    readonly property bool charging: hasBattery && bat.state === UPowerDeviceState.Charging
    readonly property bool full: hasBattery && bat.state === UPowerDeviceState.FullyCharged
    readonly property bool pluggedNotCharging: hasBattery && !charging && !full
        && (bat.state === UPowerDeviceState.PendingCharge || !UPower.onBattery)

    function formatDuration(seconds) {
        if (!seconds || seconds <= 0)
            return "";
        const mins = Math.round(seconds / 60);
        const h = Math.floor(mins / 60);
        const m = mins % 60;
        if (h > 0)
            return h + "h " + m + "m";
        return m + "m";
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

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: ShellState.closeAll()

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Rectangle {
            width: 300
            implicitHeight: batCol.implicitHeight + 24
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.top: parent.top
            anchors.topMargin: Theme.barHeight + 8
            radius: Theme.radiusLg
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: batCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 12

                // Header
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
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.bold: true
                        color: {
                            if (root.charging || root.full)
                                return Theme.ok;
                            if (root.pluggedNotCharging)
                                return Theme.accent;
                            if (root.pct <= 15)
                                return Theme.danger;
                            if (root.pct <= 30)
                                return Theme.warn;
                            return Theme.accent;
                        }
                    }
                }

                // Battery progress & details card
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

                        // Charge bar
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 8
                            radius: 4
                            color: Theme.bgSolid

                            Rectangle {
                                width: Math.max(0, Math.min(1, root.pct / 100)) * parent.width
                                height: parent.height
                                radius: 4
                                color: {
                                    if (root.charging || root.full)
                                        return Theme.ok;
                                    if (root.pct <= 15)
                                        return Theme.danger;
                                    if (root.pct <= 30)
                                        return Theme.warn;
                                    return Theme.accent;
                                }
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
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textDim
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                visible: root.bat && root.bat.healthSupported
                                text: "Health " + Math.round(root.bat.healthPercentage) + "%"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textDim
                            }
                        }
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

                        // Toggle pill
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
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth

PanelWindow {
    id: root

    visible: ShellState.activePopup === "bluetooth"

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

    readonly property var adapter: Bluetooth.defaultAdapter

    readonly property var sortedDevices: {
        if (!adapter || !adapter.devices)
            return [];
        const raw = adapter.devices.values;
        const list = [];
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i];
            if (d && (d.name || d.deviceName || d.paired || d.connected))
                list.push(d);
        }
        list.sort((a, b) => {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1;
            if (a.paired !== b.paired)
                return a.paired ? -1 : 1;
            const na = (a.name || a.deviceName || a.address || "").toLowerCase();
            const nb = (b.name || b.deviceName || b.address || "").toLowerCase();
            return na.localeCompare(nb);
        });
        return list;
    }

    function deviceGlyph(iconName) {
        if (!iconName)
            return "󰂯";
        const ic = iconName.toLowerCase();
        if (ic.indexOf("headset") !== -1 || ic.indexOf("headphone") !== -1)
            return "󰋋";
        if (ic.indexOf("audio") !== -1 || ic.indexOf("speaker") !== -1)
            return "󰓃";
        if (ic.indexOf("mouse") !== -1)
            return "󰍽";
        if (ic.indexOf("keyboard") !== -1)
            return "󰌌";
        if (ic.indexOf("phone") !== -1)
            return "󰏲";
        if (ic.indexOf("gaming") !== -1 || ic.indexOf("joystick") !== -1)
            return "󰊗";
        return "󰂯";
    }

    onVisibleChanged: {
        if (!visible && adapter && adapter.discovering) {
            adapter.discovering = false;
        }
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
            width: 320
            implicitHeight: Math.min(430, btCol.implicitHeight + 24)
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
                id: btCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 10

                // Header
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Bluetooth"
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.text
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: root.adapter !== null
                        implicitWidth: powerLabel.implicitWidth + 14
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: root.adapter && root.adapter.enabled ? Theme.accentBg : Theme.surfaceAlt
                        border.width: 1
                        border.color: root.adapter && root.adapter.enabled ? Theme.accent : Theme.border

                        Text {
                            id: powerLabel
                            anchors.centerIn: parent
                            text: root.adapter && root.adapter.enabled ? "On" : "Off"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: root.adapter && root.adapter.enabled ? Theme.accent : Theme.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.adapter)
                                    root.adapter.enabled = !root.adapter.enabled;
                            }
                        }
                    }
                }

                // Empty / Off state
                Rectangle {
                    visible: !root.adapter || !root.adapter.enabled || root.sortedDevices.length === 0
                    Layout.fillWidth: true
                    implicitHeight: 52
                    radius: Theme.radiusSm
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: {
                            if (!root.adapter)
                                return "No Bluetooth adapter found";
                            if (!root.adapter.enabled)
                                return "Bluetooth is disabled";
                            return root.adapter.discovering ? "Scanning for devices..." : "No devices found";
                        }
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Devices list
                ListView {
                    visible: root.adapter && root.adapter.enabled && root.sortedDevices.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(250, root.sortedDevices.length * 46)
                    clip: true
                    spacing: 4
                    model: root.sortedDevices

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 42
                        radius: Theme.radiusSm
                        color: modelData.connected
                            ? Theme.accentBg
                            : (devArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                        border.width: 1
                        border.color: modelData.connected ? Theme.accent : Theme.borderSubtle

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: root.deviceGlyph(modelData.icon)
                                font.family: Theme.fontMono
                                font.pixelSize: 15
                                color: modelData.connected ? Theme.accent : Theme.textMuted
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name || modelData.deviceName || modelData.address
                                    elide: Text.ElideRight
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.weight: modelData.connected ? Font.Medium : Font.Normal
                                    color: Theme.text
                                }

                                Text {
                                    text: {
                                        if (modelData.pairing)
                                            return "Pairing...";
                                        if (modelData.connected) {
                                            if (modelData.batteryAvailable)
                                                return "Connected • " + Math.round(modelData.battery * 100) + "%";
                                            return "Connected";
                                        }
                                        return modelData.paired ? "Paired" : "Available";
                                    }
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: modelData.connected ? Theme.ok : Theme.textMuted
                                }
                            }

                            Rectangle {
                                implicitWidth: actText.implicitWidth + 14
                                implicitHeight: 24
                                radius: Theme.radiusSm
                                color: actArea.containsMouse ? Theme.surfaceHover : Theme.bgSolid
                                border.width: 1
                                border.color: Theme.border

                                Text {
                                    id: actText
                                    anchors.centerIn: parent
                                    text: modelData.connected ? "Disconnect" : (modelData.paired ? "Connect" : "Pair")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: modelData.connected ? Theme.textMuted : Theme.text
                                }

                                MouseArea {
                                    id: actArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.connected) {
                                            modelData.disconnect();
                                        } else if (modelData.paired) {
                                            modelData.connect();
                                        } else {
                                            modelData.pair();
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: devArea
                            anchors.fill: parent
                            hoverEnabled: true
                            z: -1
                        }
                    }
                }

                // Footer actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        visible: root.adapter && root.adapter.enabled
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSm
                        color: root.adapter && root.adapter.discovering
                            ? Theme.accentBg
                            : (scanArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                        border.width: 1
                        border.color: root.adapter && root.adapter.discovering ? Theme.accent : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: root.adapter && root.adapter.discovering ? "Stop Scan" : "Scan"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: root.adapter && root.adapter.discovering ? Theme.accent : Theme.textMuted
                        }

                        MouseArea {
                            id: scanArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.adapter)
                                    root.adapter.discovering = !root.adapter.discovering;
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSm
                        color: mgrArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Bluetooth App"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.text
                        }

                        MouseArea {
                            id: mgrArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["overskride"]);
                                ShellState.closeAll();
                            }
                        }
                    }
                }
            }
        }
    }
}

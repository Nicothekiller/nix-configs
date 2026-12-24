import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

ShellPopup {
    id: root

    popupId: "bluetooth"
    placement: "right"
    cardWidth: 320
    maxCardHeight: 430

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

    Component.onDestruction: {
        if (adapter && adapter.discovering)
            adapter.discovering = false;
    }

    ColumnLayout {
        width: parent.width
        spacing: 10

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

            ActionChip {
                visible: root.adapter !== null
                text: root.adapter && root.adapter.enabled ? "On" : "Off"
                mono: true
                fontSize: 10
                chipHeight: 24
                active: root.adapter && root.adapter.enabled
                mutedText: !(root.adapter && root.adapter.enabled)
                onClicked: {
                    if (root.adapter)
                        root.adapter.enabled = !root.adapter.enabled;
                }
            }
        }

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
                                    return modelData.batteryAvailable
                                        ? ("Connected • " + Math.round(modelData.battery * 100) + "%")
                                        : "Connected";
                                }
                                return modelData.paired ? "Paired" : "Available";
                            }
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: modelData.connected ? Theme.ok : Theme.textMuted
                        }
                    }

                    ActionChip {
                        text: modelData.connected ? "Disconnect" : (modelData.paired ? "Connect" : "Pair")
                        mono: true
                        fontSize: 10
                        chipHeight: 24
                        mutedText: modelData.connected
                        onClicked: {
                            if (modelData.connected)
                                modelData.disconnect();
                            else if (modelData.paired)
                                modelData.connect();
                            else
                                modelData.pair();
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

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ActionChip {
                visible: root.adapter && root.adapter.enabled
                Layout.fillWidth: true
                text: root.adapter && root.adapter.discovering ? "Stop Scan" : "Scan"
                mono: true
                active: root.adapter && root.adapter.discovering
                mutedText: !(root.adapter && root.adapter.discovering)
                onClicked: {
                    if (root.adapter)
                        root.adapter.discovering = !root.adapter.discovering;
                }
            }

            ActionChip {
                Layout.fillWidth: true
                text: "Bluetooth App"
                mono: true
                onClicked: {
                    Quickshell.execDetached(["overskride"]);
                    ShellState.closeAll();
                }
            }
        }
    }
}

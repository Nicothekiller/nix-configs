import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

ShellPopup {
    id: root

    popupId: "power"
    placement: "center"
    cardWidth: 580
    cardPadding: 18
    dimBackdrop: true
    exclusiveFocus: true
    handleEscape: false

    readonly property var actions: [
        { key: "1", label: "Lock", icon: "󰌾", action: "lock", cmd: [], danger: false },
        { key: "2", label: "Lock & Suspend", icon: "󰤄", action: "suspend", cmd: ["systemctl", "suspend"], danger: false },
        { key: "3", label: "Logout", icon: "󰍃", action: "logout", cmd: [], danger: false },
        { key: "4", label: "Reboot", icon: "󰜉", action: "cmd", cmd: ["systemctl", "reboot"], danger: false },
        { key: "5", label: "Power Off", icon: "󰐥", action: "cmd", cmd: ["systemctl", "poweroff"], danger: true }
    ]

    function trigger(item) {
        if (!item)
            return;
        if (item.action === "lock") {
            ShellState.lock();
        } else if (item.action === "suspend") {
            ShellState.lock();
            Quickshell.execDetached(item.cmd);
        } else if (item.action === "logout") {
            ShellState.closeAll();
            Hyprland.dispatch("hl.dsp.exit()");
        } else {
            ShellState.closeAll();
            Quickshell.execDetached(item.cmd);
        }
    }

    Component.onCompleted: powerRoot.forceActiveFocus()

    Item {
        id: powerRoot
        width: parent.width
        implicitHeight: powerRow.implicitHeight
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                ShellState.closeAll();
                event.accepted = true;
                return;
            }
            const idx = event.key - Qt.Key_1;
            if (idx >= 0 && idx < root.actions.length) {
                root.trigger(root.actions[idx]);
                event.accepted = true;
            }
        }

        RowLayout {
            id: powerRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Repeater {
                model: root.actions

                delegate: Rectangle {
                    required property var modelData
                    implicitWidth: 100
                    implicitHeight: 84
                    radius: Theme.radiusMd
                    color: btnArea.containsMouse
                        ? (modelData.danger ? Theme.dangerBg : Theme.surfaceHover)
                        : Theme.surfaceAlt
                    border.width: 1
                    border.color: btnArea.containsMouse
                        ? (modelData.danger ? Theme.danger : Theme.accent)
                        : Theme.border

                    // Keybind badge (1-5)
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 6
                        width: 16
                        height: 16
                        radius: 4
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: modelData.key
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textDim
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.icon
                            font.family: Theme.fontMono
                            font.pixelSize: 22
                            color: modelData.danger ? Theme.danger : Theme.text
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.label
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            color: Theme.textMuted
                        }
                    }

                    MouseArea {
                        id: btnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.trigger(modelData)
                    }
                }
            }
        }
    }
}

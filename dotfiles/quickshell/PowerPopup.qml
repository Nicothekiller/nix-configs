import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: ShellState.activePopup === "power"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-popup"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: ShellState.closeAll()

        Rectangle {
            anchors.fill: parent
            color: "#77000000"

            MouseArea {
                anchors.fill: parent
                onClicked: ShellState.closeAll()
            }
        }

        Rectangle {
            width: 440
            implicitHeight: powerRow.implicitHeight + 36
            anchors.centerIn: parent
            radius: Theme.radiusLg
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            RowLayout {
                id: powerRow
                anchors.centerIn: parent
                spacing: 12

                Repeater {
                    model: [
                        { label: "Lock", icon: "󰌾", action: "lock", cmd: [], danger: false },
                        { label: "Logout", icon: "󰍃", action: "cmd", cmd: ["hyprctl", "dispatch", "exit"], danger: false },
                        { label: "Reboot", icon: "󰜉", action: "cmd", cmd: ["systemctl", "reboot"], danger: false },
                        { label: "Power Off", icon: "󰐥", action: "cmd", cmd: ["systemctl", "poweroff"], danger: true }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: 92
                        implicitHeight: 78
                        radius: Theme.radiusMd
                        color: btnArea.containsMouse
                            ? (modelData.danger ? Theme.dangerBg : Theme.surfaceHover)
                            : Theme.surfaceAlt
                        border.width: 1
                        border.color: btnArea.containsMouse
                            ? (modelData.danger ? Theme.danger : Theme.accent)
                            : Theme.border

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
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: btnArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.action === "lock") {
                                    ShellState.lock();
                                } else {
                                    ShellState.closeAll();
                                    Quickshell.execDetached(modelData.cmd);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    visible: OsdService.active && !NotificationService.dnd && !ShellState.locked

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
    }

    margins {
        top: Theme.barHeight + 12
    }

    implicitWidth: Math.max(220, Math.min(360, pillRow.implicitWidth + 28))
    implicitHeight: Math.max(44, pillRow.implicitHeight + 16)
    color: "transparent"

    readonly property color toneColor: {
        if (OsdService.tone === "ok")
            return Theme.ok;
        if (OsdService.tone === "warn")
            return Theme.warn;
        if (OsdService.tone === "danger")
            return Theme.danger;
        return Theme.accent;
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusLg
        color: Theme.surface
        border.width: 1
        border.color: Theme.border

        RowLayout {
            id: pillRow
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 14
            anchors.topMargin: 8
            anchors.bottomMargin: 8
            spacing: 10

            // Icon pill
            Rectangle {
                implicitWidth: 30
                implicitHeight: 30
                radius: Theme.radiusSm
                color: Theme.surfaceAlt

                Text {
                    anchors.centerIn: parent
                    text: OsdService.icon
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    color: root.toneColor
                }
            }

            // Content column (Title + Progress bar OR Subtitle)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: OsdService.title
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.text
                    }

                    Text {
                        visible: OsdService.valueText.length > 0
                        text: OsdService.valueText
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        font.bold: true
                        color: root.toneColor
                    }
                }

                // Progress bar (volume / brightness)
                Rectangle {
                    visible: OsdService.hasProgress
                    Layout.fillWidth: true
                    Layout.minimumWidth: 140
                    implicitHeight: 5
                    radius: 3
                    color: Theme.surfaceAlt

                    Rectangle {
                        width: Math.max(0, Math.min(1, OsdService.progress)) * parent.width
                        height: parent.height
                        radius: 3
                        color: root.toneColor

                        Behavior on width {
                            NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
                        }
                    }
                }

                // Subtitle (device name / charger info / etc.)
                Text {
                    visible: !OsdService.hasProgress && OsdService.subtitle.length > 0
                    Layout.fillWidth: true
                    text: OsdService.subtitle
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.textMuted
                }
            }
        }
    }
}

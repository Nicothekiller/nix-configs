import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire

PanelWindow {
    id: root

    visible: ShellState.activePopup === "volume"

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

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: ShellState.closeAll()

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Rectangle {
            width: 280
            implicitHeight: volCol.implicitHeight + 24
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
                id: volCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: root.sink ? (root.sink.description || root.sink.name || "Output") : "No Audio Output"
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.text
                    }

                    Text {
                        text: Math.round(root.volume * 100) + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: root.muted ? Theme.danger : Theme.accent
                    }
                }

                // Interactive slider
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 24

                    Rectangle {
                        id: track
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 6
                        radius: 3
                        color: Theme.surfaceAlt

                        Rectangle {
                            width: Math.max(0, Math.min(1, root.volume / 1.0)) * track.width
                            height: parent.height
                            radius: 3
                            color: root.muted ? Theme.textDim : Theme.accent
                        }
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        y: (parent.height - height) / 2
                        x: Math.max(0, Math.min(1, root.volume / 1.0)) * (parent.width - width)
                        color: root.muted ? Theme.textMuted : Theme.text
                        border.width: 2
                        border.color: Theme.bgSolid
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        function updateFromMouse(mx) {
                            if (!root.sink || !root.sink.audio)
                                return;
                            const ratio = Math.max(0, Math.min(1, mx / width));
                            root.sink.audio.volume = ratio;
                            if (ratio > 0 && root.sink.audio.muted) {
                                root.sink.audio.muted = false;
                            }
                        }

                        onPressed: mouse => updateFromMouse(mouse.x)
                        onPositionChanged: mouse => {
                            if (pressed)
                                updateFromMouse(mouse.x);
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSm
                        color: root.muted ? Theme.dangerBg : (muteArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                        border.width: 1
                        border.color: root.muted ? Theme.danger : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: root.muted ? "Unmute" : "Mute"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: root.muted ? Theme.danger : Theme.text
                        }

                        MouseArea {
                            id: muteArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.sink && root.sink.audio) {
                                    root.sink.audio.muted = !root.sink.audio.muted;
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSm
                        color: mixerArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Mixer"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.text
                        }

                        MouseArea {
                            id: mixerArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["pavucontrol"]);
                                ShellState.closeAll();
                            }
                        }
                    }
                }
            }
        }
    }
}

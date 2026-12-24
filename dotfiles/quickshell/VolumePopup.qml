import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

ShellPopup {
    id: root

    popupId: "volume"
    placement: "right"
    cardWidth: 280

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0

    ColumnLayout {
        width: parent.width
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
                    width: Math.max(0, Math.min(1, root.volume)) * track.width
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
                x: Math.max(0, Math.min(1, root.volume)) * (parent.width - width)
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
                    if (ratio > 0 && root.sink.audio.muted)
                        root.sink.audio.muted = false;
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

            ActionChip {
                Layout.fillWidth: true
                text: root.muted ? "Unmute" : "Mute"
                mono: true
                variant: root.muted ? "danger" : "default"
                active: root.muted
                onClicked: {
                    if (root.sink && root.sink.audio)
                        root.sink.audio.muted = !root.sink.audio.muted;
                }
            }

            ActionChip {
                Layout.fillWidth: true
                text: "Mixer"
                mono: true
                onClicked: {
                    Quickshell.execDetached(["pavucontrol"]);
                    ShellState.closeAll();
                }
            }
        }
    }
}

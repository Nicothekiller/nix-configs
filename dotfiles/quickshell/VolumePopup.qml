import QtQuick
import QtQuick.Layouts
import Quickshell

ShellPopup {
    id: root

    popupId: "volume"
    placement: "right"
    cardWidth: 280

    readonly property var sink: SystemState.audioSink
    readonly property bool muted: SystemState.audioMuted
    readonly property real volume: SystemState.audioVolume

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
                text: SystemState.audioPercent + "%"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: root.muted ? Theme.danger : Theme.accent
            }
        }

        SeekSlider {
            Layout.fillWidth: true
            implicitHeight: 24
            value: root.volume
            interactive: root.sink !== null && root.sink.audio !== null
            fillColor: root.muted ? Theme.textDim : Theme.accent
            thumbColor: root.muted ? Theme.textMuted : Theme.text
            onMoved: ratio => {
                if (!root.sink || !root.sink.audio)
                    return;
                root.sink.audio.volume = ratio;
                if (ratio > 0 && root.sink.audio.muted)
                    root.sink.audio.muted = false;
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

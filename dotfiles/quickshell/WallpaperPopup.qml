import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: ShellState.activePopup === "wallpaper"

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

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: ShellState.closeAll()

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Rectangle {
            width: 390
            height: 330
            anchors.left: parent.left
            anchors.leftMargin: 10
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
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Wallpapers"
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.text
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: randLabel.implicitWidth + 14
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: randArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: randLabel
                            anchors.centerIn: parent
                            text: "󰒟 Random"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.text
                        }

                        MouseArea {
                            id: randArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperService.nextRandom()
                        }
                    }
                }

                GridView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: 120
                    cellHeight: 80
                    model: WallpaperService.wallpapers

                    delegate: Item {
                        required property string modelData
                        width: 116
                        height: 76

                        readonly property bool isCurrent: WallpaperService.currentPath === modelData

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: Theme.radiusSm
                            color: Theme.surfaceAlt
                            border.width: isCurrent ? 2 : 1
                            border.color: isCurrent ? Theme.accent : Theme.border
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: isCurrent ? 2 : 1
                                source: "file://" + modelData.split("/").map(encodeURIComponent).join("/")
                                fillMode: Image.PreserveAspectCrop
                                sourceSize.width: 240
                                sourceSize.height: 150
                                asynchronous: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WallpaperService.setWallpaper(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}

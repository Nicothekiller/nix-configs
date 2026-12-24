import QtQuick
import QtQuick.Layouts

ShellPopup {
    popupId: "wallpaper"
    placement: "left"
    cardWidth: 390
    cardHeight: 330

    ColumnLayout {
        anchors.fill: parent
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

            ActionChip {
                text: "󰒟 Random"
                mono: true
                chipHeight: 24
                onClicked: WallpaperService.nextRandom()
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

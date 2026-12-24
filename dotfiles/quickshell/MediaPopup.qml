import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris

ShellPopup {
    id: root

    popupId: "media"
    placement: "top-center"
    cardWidth: 360
    cardPadding: 14

    property int selectedIndex: -1
    property real displayPosition: 0

    readonly property var players: Mpris.players.values

    readonly property var activePlayer: {
        if (players.length === 0)
            return null;
        if (selectedIndex >= 0 && selectedIndex < players.length)
            return players[selectedIndex];
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing)
                return players[i];
        }
        return players[0];
    }

    function syncPosition() {
        displayPosition = (activePlayer && activePlayer.positionSupported) ? activePlayer.position : 0;
    }

    function formatTime(secs) {
        if (!secs || secs < 0)
            return "0:00";
        const total = Math.floor(secs);
        const m = Math.floor(total / 60);
        const s = total % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    Component.onCompleted: syncPosition()
    onActivePlayerChanged: syncPosition()

    Connections {
        target: root.activePlayer
        function onTrackChanged() {
            root.syncPosition();
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.activePlayer !== null && root.activePlayer.isPlaying
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionSupported)
                root.displayPosition = root.activePlayer.position;
        }
    }

    ColumnLayout {
        width: parent.width
        spacing: 12

        RowLayout {
            visible: root.players.length > 1
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: root.players

                delegate: ActionChip {
                    required property var modelData
                    required property int index
                    text: modelData.identity || ("Player " + (index + 1))
                    mono: true
                    fontSize: 10
                    chipHeight: 24
                    active: root.activePlayer === modelData
                    mutedText: root.activePlayer !== modelData
                    onClicked: root.selectedIndex = index
                }
            }

            Item { Layout.fillWidth: true }
        }

        Rectangle {
            visible: root.activePlayer === null
            Layout.fillWidth: true
            implicitHeight: 64
            radius: Theme.radiusSm
            color: Theme.surfaceAlt
            border.width: 1
            border.color: Theme.borderSubtle

            Text {
                anchors.centerIn: parent
                text: "No active media player"
                font.family: Theme.fontSans
                font.pixelSize: 12
                color: Theme.textMuted
            }
        }

        RowLayout {
            visible: root.activePlayer !== null
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                implicitWidth: 88
                implicitHeight: 88
                radius: Theme.radiusMd
                color: Theme.surfaceAlt
                border.width: 1
                border.color: Theme.border
                clip: true

                Image {
                    id: artImg
                    anchors.fill: parent
                    source: root.activePlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: !artImg.visible
                    text: "󰎈"
                    font.family: Theme.fontMono
                    font.pixelSize: 28
                    color: Theme.textDim
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Rectangle {
                    visible: root.activePlayer && root.activePlayer.identity
                    implicitWidth: idLabel.implicitWidth + 10
                    implicitHeight: 18
                    radius: 4
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Text {
                        id: idLabel
                        anchors.centerIn: parent
                        text: root.activePlayer ? (root.activePlayer.identity || "") : ""
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.accent
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.activePlayer && root.activePlayer.trackTitle
                        ? root.activePlayer.trackTitle
                        : "Unknown Track"
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.activePlayer && root.activePlayer.trackArtist
                    text: root.activePlayer ? (root.activePlayer.trackArtist || "") : ""
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.textMuted
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.activePlayer && root.activePlayer.trackAlbum
                    text: root.activePlayer ? (root.activePlayer.trackAlbum || "") : ""
                    elide: Text.ElideRight
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    color: Theme.textDim
                }
            }
        }

        ColumnLayout {
            visible: root.activePlayer !== null
                && root.activePlayer.lengthSupported
                && root.activePlayer.length > 0
            Layout.fillWidth: true
            spacing: 4

            Item {
                id: seekBar
                Layout.fillWidth: true
                implicitHeight: 16

                readonly property real ratio: root.activePlayer && root.activePlayer.length > 0
                    ? Math.max(0, Math.min(1, root.displayPosition / root.activePlayer.length))
                    : 0

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 5
                    radius: 3
                    color: Theme.surfaceAlt

                    Rectangle {
                        width: seekBar.ratio * parent.width
                        height: parent.height
                        radius: 3
                        color: Theme.accent
                    }
                }

                Rectangle {
                    visible: root.activePlayer && root.activePlayer.canSeek
                    width: 11
                    height: 11
                    radius: 6
                    y: (parent.height - height) / 2
                    x: seekBar.ratio * (parent.width - width)
                    color: Theme.text
                    border.width: 2
                    border.color: Theme.bgSolid
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: root.activePlayer !== null && root.activePlayer.canSeek
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                    function seekTo(mx) {
                        if (!root.activePlayer || !root.activePlayer.canSeek || root.activePlayer.length <= 0)
                            return;
                        const target = Math.max(0, Math.min(1, mx / width)) * root.activePlayer.length;
                        root.activePlayer.position = target;
                        root.displayPosition = target;
                    }

                    onPressed: mouse => seekTo(mouse.x)
                    onPositionChanged: mouse => {
                        if (pressed)
                            seekTo(mouse.x);
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: root.formatTime(root.displayPosition)
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textDim
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.activePlayer ? root.formatTime(root.activePlayer.length) : "0:00"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textDim
                }
            }
        }

        RowLayout {
            visible: root.activePlayer !== null
            Layout.alignment: Qt.AlignHCenter
            spacing: 14

            Rectangle {
                implicitWidth: 34
                implicitHeight: 34
                radius: 17
                color: prevBtnArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                opacity: root.activePlayer && root.activePlayer.canGoPrevious ? 1.0 : 0.4

                Text {
                    anchors.centerIn: parent
                    text: "󰒮"
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    color: Theme.text
                }

                MouseArea {
                    id: prevBtnArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.activePlayer !== null && root.activePlayer.canGoPrevious
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activePlayer.previous()
                }
            }

            Rectangle {
                implicitWidth: 42
                implicitHeight: 42
                radius: 21
                color: playBtnArea.containsMouse ? Theme.text : Theme.accent

                Text {
                    anchors.centerIn: parent
                    text: root.activePlayer && root.activePlayer.isPlaying ? "󰏤" : "󰐊"
                    font.family: Theme.fontMono
                    font.pixelSize: 18
                    color: Theme.accentText
                }

                MouseArea {
                    id: playBtnArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.activePlayer !== null && root.activePlayer.canTogglePlaying
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activePlayer.togglePlaying()
                }
            }

            Rectangle {
                implicitWidth: 34
                implicitHeight: 34
                radius: 17
                color: nextBtnArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                opacity: root.activePlayer && root.activePlayer.canGoNext ? 1.0 : 0.4

                Text {
                    anchors.centerIn: parent
                    text: "󰒭"
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    color: Theme.text
                }

                MouseArea {
                    id: nextBtnArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.activePlayer !== null && root.activePlayer.canGoNext
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activePlayer.next()
                }
            }
        }
    }
}

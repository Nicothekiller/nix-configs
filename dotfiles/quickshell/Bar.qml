import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Widgets

PanelWindow {
    id: barWindow

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-bar"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Auto

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Theme.barHeight
    color: "transparent"

    // Track default PipeWire sink so volume/muted stay reactive.
    property bool trayExpanded: false

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property bool audioMuted: audioSink && audioSink.audio ? audioSink.audio.muted : false
    readonly property int audioPercent: audioSink && audioSink.audio ? Math.round(audioSink.audio.volume * 100) : 0

    // Find the first actively playing MPRIS player; null hides the widget.
    readonly property var activePlayer: {
        const players = Mpris.players.values;
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing) {
                return players[i];
            }
        }
        return null;
    }

    readonly property var sortedWorkspaces: {
        const raw = Hyprland.workspaces.values;
        const list = [];
        for (let i = 0; i < raw.length; i++) {
            const ws = raw[i];
            if (ws && ws.id > 0)
                list.push(ws);
        }
        list.sort((a, b) => a.id - b.id);
        return list;
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Theme.borderSubtle
        }

        // === LEFT SECTION ===
        RowLayout {
            id: leftSection
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // App Launcher Button
            Rectangle {
                implicitWidth: 28
                implicitHeight: 26
                radius: Theme.radiusSm
                color: ShellState.activePopup === "launcher"
                    ? Theme.accentBg
                    : (launcherHover.containsMouse ? Theme.surfaceHover : "transparent")

                Text {
                    anchors.centerIn: parent
                    text: "󰣇"
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                    color: ShellState.activePopup === "launcher" ? Theme.accent : Theme.text
                }

                MouseArea {
                    id: launcherHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("launcher")
                }
            }

            // Wallpaper Picker / Next Button
            Rectangle {
                implicitWidth: 28
                implicitHeight: 26
                radius: Theme.radiusSm
                color: ShellState.activePopup === "wallpaper"
                    ? Theme.accentBg
                    : (wpHover.containsMouse ? Theme.surfaceHover : "transparent")

                Text {
                    anchors.centerIn: parent
                    text: "󰸉"
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    color: ShellState.activePopup === "wallpaper" ? Theme.accent : Theme.textMuted
                }

                MouseArea {
                    id: wpHover
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            WallpaperService.nextRandom();
                        } else {
                            ShellState.toggle("wallpaper");
                        }
                    }
                }
            }

            Rectangle {
                implicitWidth: 1
                implicitHeight: 14
                color: Theme.border
            }

            // Hyprland Workspaces
            Item {
                implicitWidth: wsRow.implicitWidth
                implicitHeight: 26

                Row {
                    id: wsRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Repeater {
                        model: barWindow.sortedWorkspaces

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isFocused: Hyprland.focusedWorkspace
                                && Hyprland.focusedWorkspace.id === modelData.id

                            implicitWidth: isFocused ? 26 : 22
                            implicitHeight: 22
                            radius: Theme.radiusSm
                            color: isFocused
                                ? Theme.accent
                                : (wsArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)

                            Behavior on implicitWidth {
                                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.id
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: isFocused
                                color: isFocused ? Theme.accentText : Theme.textMuted
                            }

                            MouseArea {
                                id: wsArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Hyprland.dispatch("workspace " + modelData.id)
                            }
                        }
                    }
                }

                WheelHandler {
                    onWheel: event => {
                        if (event.angleDelta.y > 0) {
                            Hyprland.dispatch("workspace e-1");
                        } else if (event.angleDelta.y < 0) {
                            Hyprland.dispatch("workspace e+1");
                        }
                    }
                }
            }
        }

        // === CENTER SECTION ===
        RowLayout {
            id: centerSection
            anchors.centerIn: parent
            spacing: 10

            // Clock
            Text {
                text: Qt.formatDateTime(clock.date, "ddd MMM d  HH:mm")
                font.family: Theme.fontMono
                font.pixelSize: 12
                font.weight: Font.Medium
                color: Theme.text
            }

            // Music Player (visible ONLY while actively playing)
            Rectangle {
                visible: barWindow.activePlayer !== null
                implicitHeight: 24
                implicitWidth: visible ? Math.min(musicRow.implicitWidth + 16, 280) : 0
                radius: Theme.radiusSm
                color: Theme.surfaceAlt
                border.width: 1
                border.color: Theme.border
                clip: true

                RowLayout {
                    id: musicRow
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    Text {
                        text: "󰎈"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: Theme.accent
                    }

                    Text {
                        Layout.maximumWidth: 165
                        text: {
                            const p = barWindow.activePlayer;
                            if (!p)
                                return "";
                            const title = p.trackTitle || "Playing";
                            const artist = p.trackArtist || "";
                            return artist ? (artist + " — " + title) : title;
                        }
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: Theme.text
                    }

                    Text {
                        text: "󰒮"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: prevArea.containsMouse ? Theme.text : Theme.textMuted
                        MouseArea {
                            id: prevArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (barWindow.activePlayer) barWindow.activePlayer.previous()
                        }
                    }

                    Text {
                        text: "󰏤"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: pauseArea.containsMouse ? Theme.accent : Theme.text
                        MouseArea {
                            id: pauseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (barWindow.activePlayer) barWindow.activePlayer.togglePlaying()
                        }
                    }

                    Text {
                        text: "󰒭"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: nextArea.containsMouse ? Theme.text : Theme.textMuted
                        MouseArea {
                            id: nextArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (barWindow.activePlayer) barWindow.activePlayer.next()
                        }
                    }
                }
            }
        }

        // === RIGHT SECTION ===
        RowLayout {
            id: rightSection
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Expandable System Tray (hidden by default)
            Row {
                spacing: 4
                visible: SystemTray.items.values.length > 0

                Row {
                    spacing: 4
                    visible: barWindow.trayExpanded

                    Repeater {
                        model: SystemTray.items

                        delegate: Rectangle {
                            id: trayDelegate
                            required property SystemTrayItem modelData

                            implicitWidth: 24
                            implicitHeight: 24
                            radius: Theme.radiusSm
                            color: trayMouse.containsMouse ? Theme.surfaceHover : "transparent"

                            QsMenuAnchor {
                                id: menuAnchor
                                menu: trayDelegate.modelData.menu
                                anchor.item: trayDelegate
                                anchor.edges: Edges.Bottom
                            }

                            IconImage {
                                anchors.centerIn: parent
                                width: 15
                                height: 15
                                source: modelData.icon
                            }

                            MouseArea {
                                id: trayMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        if (modelData.hasMenu) {
                                            menuAnchor.updateAnchor();
                                            menuAnchor.open();
                                        }
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        modelData.secondaryActivate();
                                    } else {
                                        if (modelData.onlyMenu && modelData.hasMenu) {
                                            menuAnchor.updateAnchor();
                                            menuAnchor.open();
                                        } else {
                                            modelData.activate();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: Theme.radiusSm
                    color: barWindow.trayExpanded
                        ? Theme.accentBg
                        : (trayToggleArea.containsMouse ? Theme.surfaceHover : "transparent")

                    Text {
                        anchors.centerIn: parent
                        text: barWindow.trayExpanded ? "󰅂" : "󰅁"
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: barWindow.trayExpanded ? Theme.accent : Theme.textMuted
                    }

                    MouseArea {
                        id: trayToggleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: barWindow.trayExpanded = !barWindow.trayExpanded
                    }
                }
            }

            Rectangle {
                visible: SystemTray.items.values.length > 0
                implicitWidth: 1
                implicitHeight: 14
                color: Theme.border
            }

            // Notifications Button
            Rectangle {
                implicitWidth: notifRow.implicitWidth + 12
                implicitHeight: 26
                radius: Theme.radiusSm
                color: ShellState.activePopup === "notifications"
                    ? Theme.accentBg
                    : (notifMouse.containsMouse ? Theme.surfaceHover : "transparent")

                Row {
                    id: notifRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        text: NotificationService.dnd ? "󰂛" : "󰂚"
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        color: NotificationService.dnd
                            ? Theme.textDim
                            : (ShellState.activePopup === "notifications" || NotificationService.unreadCount > 0
                                ? Theme.accent
                                : Theme.textMuted)
                    }

                    Text {
                        visible: NotificationService.unreadCount > 0
                        text: NotificationService.unreadCount > 9 ? "9+" : NotificationService.unreadCount
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: notifMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        ShellState.toggle("notifications");
                        if (ShellState.activePopup === "notifications") {
                            NotificationService.markRead();
                        }
                    }
                }
            }

            // Wi-Fi / Network Button
            Rectangle {
                implicitWidth: netRow.implicitWidth + 12
                implicitHeight: 26
                radius: Theme.radiusSm
                color: ShellState.activePopup === "wifi"
                    ? Theme.accentBg
                    : (netMouse.containsMouse ? Theme.surfaceHover : "transparent")

                Row {
                    id: netRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: {
                            if (NetworkService.connectionType === "ethernet")
                                return "󰈀";
                            if (!NetworkService.wifiEnabled || !NetworkService.connected)
                                return "󰤮";
                            if (NetworkService.signal >= 75)
                                return "󰤨";
                            if (NetworkService.signal >= 50)
                                return "󰤥";
                            if (NetworkService.signal >= 25)
                                return "󰤢";
                            return "󰤟";
                        }
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: NetworkService.connected
                            ? (ShellState.activePopup === "wifi" ? Theme.accent : Theme.text)
                            : Theme.textDim
                    }
                }

                MouseArea {
                    id: netMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        ShellState.toggle("wifi");
                        if (ShellState.activePopup === "wifi") {
                            NetworkService.refresh();
                            NetworkService.scanNetworks();
                        }
                    }
                }
            }

            // Volume Button
            Rectangle {
                implicitWidth: volRow.implicitWidth + 12
                implicitHeight: 26
                radius: Theme.radiusSm
                color: ShellState.activePopup === "volume"
                    ? Theme.accentBg
                    : (volMouse.containsMouse ? Theme.surfaceHover : "transparent")

                Row {
                    id: volRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: {
                            if (barWindow.audioMuted || barWindow.audioPercent === 0)
                                return "󰝟";
                            if (barWindow.audioPercent < 35)
                                return "󰕿";
                            if (barWindow.audioPercent < 70)
                                return "󰖀";
                            return "󰕾";
                        }
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: barWindow.audioMuted
                            ? Theme.danger
                            : (ShellState.activePopup === "volume" ? Theme.accent : Theme.text)
                    }

                    Text {
                        text: barWindow.audioPercent + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: barWindow.audioMuted ? Theme.textDim : Theme.textMuted
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: volMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton) {
                            if (barWindow.audioSink && barWindow.audioSink.audio) {
                                barWindow.audioSink.audio.muted = !barWindow.audioSink.audio.muted;
                            }
                        } else {
                            ShellState.toggle("volume");
                        }
                    }
                }

                WheelHandler {
                    onWheel: event => {
                        if (!barWindow.audioSink || !barWindow.audioSink.audio)
                            return;
                        const step = 0.05;
                        const delta = event.angleDelta.y > 0 ? step : -step;
                        const next = Math.max(0, Math.min(1.5, barWindow.audioSink.audio.volume + delta));
                        barWindow.audioSink.audio.volume = next;
                        if (next > 0 && barWindow.audioSink.audio.muted) {
                            barWindow.audioSink.audio.muted = false;
                        }
                    }
                }
            }
        }
    }
}

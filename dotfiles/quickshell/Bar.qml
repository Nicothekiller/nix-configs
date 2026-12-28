import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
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

    // Only one screen needs an active Wayland IdleInhibitor.
    IdleInhibitor {
        window: barWindow
        enabled: ShellState.idleInhibited && !ShellState.locked
            && Quickshell.screens.length > 0 && barWindow.screen === Quickshell.screens[0]
    }

    readonly property var hyprMonitor: {
        const name = barWindow.screen ? barWindow.screen.name : "";
        if (!name)
            return null;
        const mons = Hyprland.monitors.values;
        for (let i = 0; i < mons.length; i++) {
            if (mons[i] && mons[i].name === name)
                return mons[i];
        }
        return null;
    }

    readonly property var monitorWorkspaces: {
        const all = SystemState.sortedWorkspaces;
        const mon = barWindow.hyprMonitor;
        const screenName = barWindow.screen ? barWindow.screen.name : "";
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const ws = all[i];
            if (!ws || !ws.monitor)
                continue;
            if (mon ? (ws.monitor.id === mon.id) : (ws.monitor.name === screenName))
                out.push(ws);
        }
        return out;
    }

    readonly property var pinnedTrayItems: {
        const items = SystemTray.items.values;
        const out = [];
        for (let i = 0; i < items.length; i++) {
            if (TrayService.isPinned(items[i]))
                out.push(items[i]);
        }
        return out;
    }

    component BarButton: Rectangle {
        id: btn
        property bool active: false
        property int padX: 12
        property int minWidth: 0
        property int btnHeight: 26
        property int acceptedButtons: Qt.LeftButton
        readonly property alias hovered: btnArea.containsMouse
        default property alias content: contentSlot.data
        signal clicked(var mouse)

        implicitWidth: Math.max(minWidth, contentSlot.childrenRect.width + padX)
        implicitHeight: btnHeight
        radius: Theme.radiusSm
        color: active
            ? Theme.accentBg
            : (btnArea.containsMouse ? Theme.surfaceHover : "transparent")

        Item {
            id: contentSlot
            anchors.centerIn: parent
            width: childrenRect.width
            height: childrenRect.height
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: btn.acceptedButtons
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => btn.clicked(mouse)
        }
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
            BarButton {
                active: ShellState.activePopup === "launcher"
                minWidth: 28
                padX: 0
                onClicked: ShellState.toggle("launcher")

                Text {
                    text: ""
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                    color: ShellState.activePopup === "launcher" ? Theme.accent : Theme.text
                }
            }

            // Wallpaper Picker / Next Button
            BarButton {
                active: ShellState.activePopup === "wallpaper"
                minWidth: 28
                padX: 0
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        WallpaperService.nextRandom();
                    else
                        ShellState.toggle("wallpaper");
                }

                Text {
                    text: "󰸉"
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    color: ShellState.activePopup === "wallpaper" ? Theme.accent : Theme.textMuted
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
                        model: barWindow.monitorWorkspaces

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isFocused: modelData.focused
                            readonly property bool isActive: modelData.active

                            implicitWidth: isFocused ? 26 : (isActive ? 24 : 22)
                            implicitHeight: 22
                            radius: Theme.radiusSm
                            color: isFocused
                                ? Theme.accent
                                : (isActive
                                    ? Theme.accentBg
                                    : (wsArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt))
                            border.width: !isFocused && isActive ? 1 : 0
                            border.color: Theme.accent

                            Behavior on implicitWidth {
                                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.id
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.bold: isFocused || isActive
                                color: isFocused
                                    ? Theme.accentText
                                    : (isActive ? Theme.accent : Theme.textMuted)
                            }

                            MouseArea {
                                id: wsArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Hyprland.dispatch('hl.dsp.focus({ workspace = "' + modelData.id + '" })')
                            }
                        }
                    }
                }

                WheelHandler {
                    onWheel: event => {
                        const monName = barWindow.hyprMonitor
                            ? barWindow.hyprMonitor.name
                            : (barWindow.screen ? barWindow.screen.name : "");
                        if (MonitorService.safeName(monName)
                                && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name !== monName))
                            Hyprland.dispatch('hl.dsp.focus({ monitor = "' + monName + '" })');
                        if (event.angleDelta.y > 0)
                            Hyprland.dispatch('hl.dsp.focus({ workspace = "m-1" })');
                        else if (event.angleDelta.y < 0)
                            Hyprland.dispatch('hl.dsp.focus({ workspace = "m+1" })');
                    }
                }
            }
        }

        // === CENTER SECTION ===
        RowLayout {
            id: centerSection
            anchors.centerIn: parent
            spacing: 8

            // Clock (click for calendar popup)
            BarButton {
                active: ShellState.activePopup === "clock"
                padX: 14
                onClicked: ShellState.toggle("clock")

                Text {
                    text: Qt.formatDateTime(SystemState.clockDate, "ddd MMM d  HH:mm")
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: ShellState.activePopup === "clock" ? Theme.accent : Theme.text
                }
            }

            // Music Player (visible while any player is active; click for media popup)
            Rectangle {
                visible: SystemState.activePlayer !== null
                implicitHeight: 24
                implicitWidth: visible ? Math.min(musicRow.implicitWidth + 16, 280) : 0
                radius: Theme.radiusSm
                color: ShellState.activePopup === "media"
                    ? Theme.accentBg
                    : (musicBgArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                border.width: 1
                border.color: ShellState.activePopup === "media" ? Theme.accent : Theme.border
                clip: true

                MouseArea {
                    id: musicBgArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("media")
                }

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
                        color: SystemState.activePlayer && SystemState.activePlayer.isPlaying ? Theme.accent : Theme.textMuted
                    }

                    Text {
                        Layout.maximumWidth: 165
                        text: {
                            const p = SystemState.activePlayer;
                            if (!p)
                                return "";
                            const title = p.trackTitle || p.identity || "Media";
                            const artist = p.trackArtist || "";
                            return artist ? (artist + " — " + title) : title;
                        }
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: SystemState.activePlayer && SystemState.activePlayer.isPlaying ? Theme.text : Theme.textMuted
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
                            onClicked: if (SystemState.activePlayer) SystemState.activePlayer.previous()
                        }
                    }

                    Text {
                        text: SystemState.activePlayer && SystemState.activePlayer.isPlaying ? "󰏤" : "󰐊"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: pauseArea.containsMouse ? Theme.accent : Theme.text
                        MouseArea {
                            id: pauseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (SystemState.activePlayer) SystemState.activePlayer.togglePlaying()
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
                            onClicked: if (SystemState.activePlayer) SystemState.activePlayer.next()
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

            // System Tray: pinned icons on bar + downward popup toggle for all items
            Row {
                spacing: 4
                visible: SystemTray.items.values.length > 0

                Repeater {
                    model: barWindow.pinnedTrayItems

                    delegate: BarButton {
                        required property SystemTrayItem modelData
                        minWidth: 24
                        btnHeight: 24
                        padX: 0
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton)
                                TrayService.activateItem(modelData, true, true);
                            else if (mouse.button === Qt.MiddleButton)
                                modelData.secondaryActivate();
                            else
                                TrayService.activateItem(modelData, false, true);
                        }

                        IconImage {
                            width: 15
                            height: 15
                            source: modelData.icon
                        }
                    }
                }

                BarButton {
                    active: ShellState.activePopup === "tray"
                    minWidth: 24
                    btnHeight: 24
                    padX: 0
                    onClicked: TrayService.openTrayList()

                    Text {
                        text: ShellState.activePopup === "tray" ? "󰅃" : "󰅀"
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: ShellState.activePopup === "tray" ? Theme.accent : Theme.textMuted
                    }
                }
            }

            Rectangle {
                visible: SystemTray.items.values.length > 0
                implicitWidth: 1
                implicitHeight: 14
                color: Theme.border
            }

            // Tailscale Button (left-click: popup, right-click: toggle on/off)
            BarButton {
                active: ShellState.activePopup === "tailscale"
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        TailscaleService.toggle();
                    else
                        ShellState.toggle("tailscale");
                }

                Text {
                    text: "󰖂"
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    color: {
                        if (TailscaleService.hasError)
                            return Theme.danger;
                        if (TailscaleService.busy)
                            return Theme.warn;
                        if (TailscaleService.connected)
                            return ShellState.activePopup === "tailscale" ? Theme.accent : Theme.text;
                        return Theme.textDim;
                    }
                }
            }

            // Notifications Button
            BarButton {
                active: ShellState.activePopup === "notifications"
                onClicked: ShellState.toggle("notifications")

                Row {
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
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Wi-Fi / Network Button
            BarButton {
                active: ShellState.activePopup === "wifi"
                onClicked: ShellState.toggle("wifi")

                Text {
                    text: {
                        if (NetworkService.connectionType === "ethernet")
                            return "󰈀";
                        if (!NetworkService.wifiEnabled || !NetworkService.connected)
                            return "󰤮";
                        return NetworkService.signalGlyph(NetworkService.signal);
                    }
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    color: NetworkService.connected
                        ? (ShellState.activePopup === "wifi" ? Theme.accent : Theme.text)
                        : Theme.textDim
                }
            }

            // Bluetooth Button
            BarButton {
                visible: SystemState.btAdapter !== null
                active: ShellState.activePopup === "bluetooth"
                onClicked: ShellState.toggle("bluetooth")

                Text {
                    text: {
                        if (!SystemState.btAdapter || !SystemState.btAdapter.enabled)
                            return "󰂲";
                        if (SystemState.btConnectedCount > 0)
                            return "󰂱";
                        return "󰂯";
                    }
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    color: {
                        if (!SystemState.btAdapter || !SystemState.btAdapter.enabled)
                            return Theme.textDim;
                        if (ShellState.activePopup === "bluetooth" || SystemState.btConnectedCount > 0)
                            return Theme.accent;
                        return Theme.text;
                    }
                }
            }

            // Volume Button
            BarButton {
                active: ShellState.activePopup === "volume"
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: mouse => {
                    if (mouse.button === Qt.MiddleButton) {
                        if (SystemState.audioSink && SystemState.audioSink.audio)
                            SystemState.audioSink.audio.muted = !SystemState.audioSink.audio.muted;
                    } else {
                        ShellState.toggle("volume");
                    }
                }

                Row {
                    spacing: 5

                    Text {
                        text: SystemState.volumeGlyph(SystemState.audioMuted, SystemState.audioPercent)
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: SystemState.audioMuted
                            ? Theme.danger
                            : (ShellState.activePopup === "volume" ? Theme.accent : Theme.text)
                    }

                    Text {
                        text: SystemState.audioPercent + "%"
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: SystemState.audioMuted ? Theme.textDim : Theme.textMuted
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                WheelHandler {
                    onWheel: event => {
                        if (!SystemState.audioSink || !SystemState.audioSink.audio)
                            return;
                        const step = 0.05;
                        const delta = event.angleDelta.y > 0 ? step : -step;
                        const next = Math.max(0, Math.min(1.5, SystemState.audioSink.audio.volume + delta));
                        SystemState.audioSink.audio.volume = next;
                        if (next > 0 && SystemState.audioSink.audio.muted)
                            SystemState.audioSink.audio.muted = false;
                    }
                }
            }

            // Battery, Power Profile & Keep-Awake Button
            BarButton {
                active: ShellState.activePopup === "battery"
                onClicked: ShellState.toggle("battery")

                Row {
                    spacing: 5

                    Text {
                        visible: ShellState.idleInhibited
                        text: "󰅶"
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        color: Theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: !SystemState.hasBattery || SystemState.powerProfile !== PowerProfile.Balanced
                        text: SystemState.powerProfileGlyph(SystemState.powerProfile)
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        color: {
                            if (SystemState.powerProfile === PowerProfile.Performance)
                                return Theme.warn;
                            if (SystemState.powerProfile === PowerProfile.PowerSaver)
                                return Theme.ok;
                            return ShellState.activePopup === "battery" ? Theme.accent : Theme.textMuted;
                        }
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: SystemState.batPlugged
                        text: "󰚥"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: SystemState.batFull ? Theme.ok : Theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: SystemState.hasBattery
                        text: {
                            if (SystemState.batCharging)
                                return "󰂄";
                            if (SystemState.batPercent >= 90)
                                return "󰁹";
                            if (SystemState.batPercent >= 70)
                                return "󰂀";
                            if (SystemState.batPercent >= 50)
                                return "󰁾";
                            if (SystemState.batPercent >= 30)
                                return "󰁼";
                            if (SystemState.batPercent >= 15)
                                return "󰁺";
                            return "󰂃";
                        }
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: {
                            if (SystemState.batCharging || SystemState.batFull)
                                return Theme.ok;
                            if (SystemState.batPlugged)
                                return ShellState.activePopup === "battery" ? Theme.accent : Theme.text;
                            if (SystemState.batPercent <= 15)
                                return Theme.danger;
                            if (SystemState.batPercent <= 30)
                                return Theme.warn;
                            return ShellState.activePopup === "battery" ? Theme.accent : Theme.text;
                        }
                    }

                    Text {
                        visible: SystemState.hasBattery
                        text: SystemState.batPercent + "%"
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        color: SystemState.batPercent <= 15 && !SystemState.batCharging && !SystemState.batPlugged
                            ? Theme.danger
                            : Theme.textMuted
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}

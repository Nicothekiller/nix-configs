pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Bluetooth

Scope {
    id: root

    // Toggle individual OSD event categories here.
    property bool enableVolume: true
    property bool enableMic: true
    property bool enableBrightness: true
    property bool enablePower: true
    property bool enableLowBattery: true
    property bool enableUsb: true
    property bool enableBluetooth: true
    property bool enableNetwork: true
    property bool enableLocks: true
    property bool enableIdleInhibit: true

    // Active OSD state consumed by OsdPopup.qml
    property bool active: false
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property string tone: "accent" // "accent" | "ok" | "warn" | "danger"
    property bool hasProgress: false
    property real progress: 0
    property string valueText: ""

    // Startup guard so initial bindings don't fire OSD popups on login
    property bool ready: false
    property int lastLowBatWarned: 100
    property var usbDeviceNames: ({})

    Timer {
        interval: 2000
        running: true
        repeat: false
        onTriggered: root.ready = true
    }

    Timer {
        id: hideTimer
        interval: 1800
        repeat: false
        onTriggered: root.active = false
    }

    function show(opts) {
        if (NotificationService.dnd || ShellState.locked)
            return;
        icon = opts.icon || "󰋼";
        title = opts.title || "";
        subtitle = opts.subtitle || "";
        tone = opts.tone || "accent";
        hasProgress = opts.hasProgress === true;
        progress = opts.progress !== undefined ? Math.max(0, Math.min(1, opts.progress)) : 0;
        valueText = opts.valueText || "";
        active = true;
        hideTimer.interval = opts.duration || 1800;
        hideTimer.restart();
    }

    // === Volume & Microphone (PipeWire) ===
    PwObjectTracker {
        objects: {
            const list = [];
            if (Pipewire.defaultAudioSink)
                list.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource)
                list.push(Pipewire.defaultAudioSource);
            return list;
        }
    }

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property var audioSource: Pipewire.defaultAudioSource

    function showVolumeOsd() {
        if (!ready || !enableVolume || !audioSink || !audioSink.audio)
            return;
        const muted = audioSink.audio.muted;
        const vol = audioSink.audio.volume;
        const pct = Math.round(vol * 100);
        let glyph = "󰕾";
        if (muted || pct === 0)
            glyph = "󰝟";
        else if (pct < 35)
            glyph = "󰕿";
        else if (pct < 70)
            glyph = "󰖀";

        show({
            icon: glyph,
            title: muted ? "Volume Muted" : "Volume",
            tone: muted ? "danger" : "accent",
            hasProgress: true,
            progress: muted ? 0 : Math.min(1, vol),
            valueText: muted ? "Muted" : (pct + "%")
        });
    }

    Connections {
        target: root.audioSink ? root.audioSink.audio : null
        function onVolumeChanged() {
            root.showVolumeOsd();
        }
        function onMutedChanged() {
            root.showVolumeOsd();
        }
    }

    Connections {
        target: root.audioSource ? root.audioSource.audio : null
        function onMutedChanged() {
            if (!root.ready || !root.enableMic || !root.audioSource || !root.audioSource.audio)
                return;
            const muted = root.audioSource.audio.muted;
            root.show({
                icon: muted ? "󰍭" : "󰍬",
                title: muted ? "Microphone Muted" : "Microphone Active",
                tone: muted ? "danger" : "ok"
            });
        }
    }

    // === Brightness (triggered via IPC after brightnessctl) ===
    function showBrightness() {
        if (!enableBrightness)
            return;
        brightnessProc.running = false;
        brightnessProc.running = true;
    }

    Process {
        id: brightnessProc
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = this.text.trim().split("\n")[0] || "";
                const parts = line.split(",");
                if (parts.length < 4)
                    return;
                const pctStr = parts[3].replace("%", "");
                const pct = parseInt(pctStr, 10);
                if (isNaN(pct))
                    return;
                let glyph = "󰃠";
                if (pct < 35)
                    glyph = "󰃞";
                else if (pct < 70)
                    glyph = "󰃟";
                root.show({
                    icon: glyph,
                    title: "Brightness",
                    tone: "accent",
                    hasProgress: true,
                    progress: pct / 100.0,
                    valueText: pct + "%"
                });
            }
        }
    }

    // === Power / Charger & Low Battery (UPower) ===
    readonly property var batDevice: UPower.displayDevice
    readonly property bool hasBattery: batDevice && batDevice.ready && batDevice.isLaptopBattery && batDevice.isPresent

    Connections {
        target: UPower
        function onOnBatteryChanged() {
            if (!root.ready || !root.enablePower || !root.hasBattery)
                return;
            const pct = Math.round(root.batDevice.percentage * 100);
            if (UPower.onBattery) {
                root.show({
                    icon: "󰚦",
                    title: "Charger Disconnected",
                    subtitle: pct + "% • On battery",
                    tone: "warn",
                    duration: 2400
                });
            } else {
                root.lastLowBatWarned = 100;
                root.show({
                    icon: "󰚥",
                    title: "Charger Connected",
                    subtitle: pct + "%",
                    tone: "ok",
                    duration: 2200
                });
            }
        }
    }

    Connections {
        target: root.batDevice
        function onPercentageChanged() {
            if (!root.ready || !root.enableLowBattery || !root.hasBattery)
                return;
            const pct = Math.round(root.batDevice.percentage * 100);
            if (!UPower.onBattery || pct > 20) {
                root.lastLowBatWarned = 100;
                return;
            }
            if (pct <= 5 && root.lastLowBatWarned > 5) {
                root.lastLowBatWarned = 5;
                root.show({
                    icon: "󰂃",
                    title: "Critical Battery",
                    subtitle: pct + "% remaining",
                    tone: "danger",
                    duration: 3500
                });
            } else if (pct <= 15 && root.lastLowBatWarned > 15) {
                root.lastLowBatWarned = 15;
                root.show({
                    icon: "󰁺",
                    title: "Low Battery",
                    subtitle: pct + "% remaining",
                    tone: "warn",
                    duration: 3000
                });
            }
        }
    }

    // === USB Connect / Disconnect (udevadm monitor) ===
    property var _usbEvent: ({})

    function handleUsbEvent(ev) {
        if (!ready || !enableUsb)
            return;
        if (ev.DEVTYPE !== "usb_device")
            return;
        const action = ev.ACTION;
        if (action !== "add" && action !== "remove")
            return;

        const key = ev.DEVPATH || "";
        const rawName = (ev.ID_MODEL_FROM_DATABASE || ev.ID_MODEL || "").replace(/_/g, " ").trim();
        const vendor = (ev.ID_VENDOR_FROM_DATABASE || ev.ID_VENDOR || "").replace(/_/g, " ").trim();
        let label = rawName;
        if (vendor && rawName && rawName.toLowerCase().indexOf(vendor.toLowerCase()) === -1) {
            label = vendor + " " + rawName;
        } else if (!label) {
            label = vendor;
        }

        if (action === "add") {
            if (key && label)
                usbDeviceNames[key] = label;
            show({
                icon: "󰕓",
                title: "USB Connected",
                subtitle: label || "USB Device",
                tone: "ok",
                duration: 2200
            });
        } else if (action === "remove") {
            const cached = key ? usbDeviceNames[key] : "";
            if (key && usbDeviceNames[key])
                delete usbDeviceNames[key];
            show({
                icon: "󰕓",
                title: "USB Disconnected",
                subtitle: cached || label || "USB Device",
                tone: "warn",
                duration: 2200
            });
        }
    }

    Process {
        id: usbMonitor
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=usb", "--property"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const trimmed = line.trim();
                if (trimmed === "") {
                    if (root._usbEvent && root._usbEvent.ACTION) {
                        root.handleUsbEvent(root._usbEvent);
                    }
                    root._usbEvent = {};
                    return;
                }
                const eq = trimmed.indexOf("=");
                if (eq > 0) {
                    const k = trimmed.slice(0, eq);
                    const v = trimmed.slice(eq + 1);
                    root._usbEvent[k] = v;
                }
            }
        }
    }

    // === Bluetooth Device Connect / Disconnect ===
    Variants {
        model: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.devices : []

        Scope {
            required property var modelData
            Connections {
                target: modelData
                function onConnectedChanged() {
                    if (!root.ready || !root.enableBluetooth)
                        return;
                    const name = modelData.name || modelData.deviceName || modelData.address;
                    root.show({
                        icon: modelData.connected ? "󰂱" : "󰂲",
                        title: modelData.connected ? "Bluetooth Connected" : "Bluetooth Disconnected",
                        subtitle: name,
                        tone: modelData.connected ? "ok" : "warn",
                        duration: 2200
                    });
                }
            }
        }
    }

    // === Network Connect / Disconnect ===
    Connections {
        target: NetworkService
        function onConnectedChanged() {
            if (!root.ready || !root.enableNetwork)
                return;
            if (NetworkService.connected) {
                const label = NetworkService.ssid
                    || (NetworkService.connectionType === "ethernet" ? "Ethernet" : "Connected");
                root.show({
                    icon: NetworkService.connectionType === "ethernet" ? "󰈀" : "󰤨",
                    title: "Network Connected",
                    subtitle: label,
                    tone: "ok",
                    duration: 2200
                });
            } else {
                root.show({
                    icon: "󰤮",
                    title: "Network Disconnected",
                    tone: "warn",
                    duration: 2200
                });
            }
        }
    }

    // === Idle Inhibit (Keep Awake) ===
    Connections {
        target: ShellState
        function onIdleInhibitedChanged() {
            if (!root.ready || !root.enableIdleInhibit)
                return;
            root.show({
                icon: ShellState.idleInhibited ? "󰅶" : "󰌾",
                title: ShellState.idleInhibited ? "Keep Awake On" : "Keep Awake Off",
                subtitle: ShellState.idleInhibited ? "Idle lock paused" : "Auto-lock resumed",
                tone: ShellState.idleInhibited ? "accent" : "ok"
            });
        }
    }

    // === Caps Lock / Num Lock (triggered via IPC) ===
    property string _pendingLockKind: ""

    function showLockState(kind) {
        if (!enableLocks)
            return;
        _pendingLockKind = kind;
        lockDelayTimer.restart();
    }

    Timer {
        id: lockDelayTimer
        interval: 45
        repeat: false
        onTriggered: {
            lockReadProc.running = false;
            const kind = root._pendingLockKind === "numlock" ? "numlock" : "capslock";
            lockReadProc.command = [
                "sh",
                "-c",
                "grep -h '^1$' /sys/class/leds/*::" + kind + "/brightness 2>/dev/null | head -n 1"
            ];
            lockReadProc.running = true;
        }
    }

    Process {
        id: lockReadProc
        stdout: StdioCollector {
            onStreamFinished: {
                const isOn = this.text.trim() === "1";
                const isNum = root._pendingLockKind === "numlock";
                root.show({
                    icon: isNum ? "󰎠" : "󰪛",
                    title: (isNum ? "Num Lock " : "Caps Lock ") + (isOn ? "On" : "Off"),
                    tone: isOn ? "accent" : "warn",
                    duration: 1400
                });
            }
        }
    }
}

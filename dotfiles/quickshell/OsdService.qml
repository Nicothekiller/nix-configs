pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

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
    property bool enablePowerProfile: true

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

    // === Volume & Microphone (PipeWire via SystemState) ===
    function showVolumeOsd() {
        if (!ready || !enableVolume || ShellState.activePopup === "volume" || !SystemState.audioSink || !SystemState.audioSink.audio)
            return;
        const muted = SystemState.audioMuted;
        const vol = SystemState.audioVolume;
        const pct = SystemState.audioPercent;

        show({
            icon: SystemState.volumeGlyph(muted, pct),
            title: muted ? "Volume Muted" : "Volume",
            tone: muted ? "danger" : "accent",
            hasProgress: true,
            progress: muted ? 0 : Math.min(1, vol),
            valueText: muted ? "Muted" : (pct + "%")
        });
    }

    Connections {
        target: SystemState.audioSink ? SystemState.audioSink.audio : null
        function onVolumeChanged() {
            root.showVolumeOsd();
        }
        function onMutedChanged() {
            root.showVolumeOsd();
        }
    }

    Connections {
        target: SystemState.audioSource ? SystemState.audioSource.audio : null
        function onMutedChanged() {
            if (!root.ready || !root.enableMic || !SystemState.audioSource || !SystemState.audioSource.audio)
                return;
            const muted = SystemState.audioSource.audio.muted;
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

    // === Power / Charger & Low Battery (UPower via SystemState) ===
    Connections {
        target: UPower
        function onOnBatteryChanged() {
            if (!root.ready || !root.enablePower || !SystemState.hasBattery)
                return;
            const pct = SystemState.batPercent;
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
        target: SystemState.batDevice
        function onPercentageChanged() {
            if (!root.ready || !root.enableLowBattery || !SystemState.hasBattery)
                return;
            const pct = SystemState.batPercent;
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
        running: root.enableUsb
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
        model: SystemState.btAdapter && SystemState.btAdapter.devices
            ? SystemState.btAdapter.devices.values
            : []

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

    // === Power Profile (power-profiles-daemon via UPower) ===
    Connections {
        target: PowerProfiles
        function onProfileChanged() {
            if (!root.ready || !root.enablePowerProfile)
                return;
            const p = PowerProfiles.profile;
            root.show({
                icon: SystemState.powerProfileGlyph(p),
                title: "Power Profile",
                subtitle: SystemState.powerProfileLabel(p),
                tone: p === PowerProfile.Performance
                    ? "warn"
                    : (p === PowerProfile.PowerSaver ? "ok" : "accent"),
                duration: 1800
            });
        }
    }

    // === Caps Lock / Num Lock (triggered via IPC, independent per key) ===
    component LockKeyReader: Scope {
        id: reader
        required property string kind
        required property string label
        required property string icon

        function trigger() {
            delayTimer.restart();
        }

        Timer {
            id: delayTimer
            interval: 45
            repeat: false
            onTriggered: {
                readProc.running = false;
                readProc.running = true;
            }
        }

        Process {
            id: readProc
            command: [
                "sh",
                "-c",
                "grep -h '^1$' /sys/class/leds/*::" + reader.kind + "/brightness 2>/dev/null | head -n 1"
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    const isOn = this.text.trim() === "1";
                    root.show({
                        icon: reader.icon,
                        title: reader.label + (isOn ? " On" : " Off"),
                        tone: isOn ? "accent" : "warn",
                        duration: 1400
                    });
                }
            }
        }
    }

    LockKeyReader {
        id: capsLockReader
        kind: "capslock"
        label: "Caps Lock"
        icon: "󰪛"
    }

    LockKeyReader {
        id: numLockReader
        kind: "numlock"
        label: "Num Lock"
        icon: "󰎠"
    }

    function showLockState(kind) {
        if (!enableLocks)
            return;
        if (kind === "numlock")
            numLockReader.trigger();
        else
            capsLockReader.trigger();
    }
}

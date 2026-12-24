pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool wifiEnabled: true
    property bool connected: false
    property string connectionType: "none" // "wifi" | "ethernet" | "none"
    property string ssid: ""
    property int signal: 0
    property var networks: []
    property bool scanning: false

    function signalGlyph(sig) {
        if (sig >= 75)
            return "󰤨";
        if (sig >= 50)
            return "󰤥";
        if (sig >= 25)
            return "󰤢";
        return "󰤟";
    }

    function splitNmcliLine(line) {
        const parts = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length && (line[i + 1] === ":" || line[i + 1] === "\\")) {
                cur += line[i + 1];
                i++;
            } else if (line[i] === ":") {
                parts.push(cur);
                cur = "";
            } else {
                cur += line[i];
            }
        }
        parts.push(cur);
        return parts;
    }

    function refresh() {
        if (!statusProc.running)
            statusProc.running = true;
    }

    function scanNetworks() {
        if (scanning)
            return;
        scanning = true;
        scanProc.running = false;
        scanProc.running = true;
    }

    function toggleWifi() {
        const next = wifiEnabled ? "off" : "on";
        Quickshell.execDetached(["nmcli", "radio", "wifi", next]);
        wifiEnabled = !wifiEnabled;
        refreshSoon.restart();
    }

    function connectTo(targetSsid) {
        if (!targetSsid || targetSsid === "")
            return;
        Quickshell.execDetached(["nmcli", "device", "wifi", "connect", targetSsid]);
        refreshSoon.restart();
    }

    function openEditor() {
        Quickshell.execDetached(["nm-connection-editor"]);
        ShellState.closeAll();
    }

    // Event-driven NetworkManager monitor (replaces aggressive 5s polling)
    Process {
        id: nmMonitor
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line && line.trim().length > 0)
                    monitorDebounce.restart();
            }
        }
    }

    Timer {
        id: monitorDebounce
        interval: 400
        repeat: false
        onTriggered: root.refresh()
    }

    // Low-frequency fallback to keep Wi-Fi signal strength fresh (only while on Wi-Fi)
    Timer {
        interval: 30000
        repeat: true
        running: root.wifiEnabled && root.connectionType === "wifi"
        onTriggered: root.refresh()
    }

    Timer {
        id: refreshSoon
        interval: 1500
        repeat: false
        onTriggered: {
            root.refresh();
            if (ShellState.activePopup === "wifi")
                root.scanNetworks();
        }
    }

    Process {
        id: statusProc
        command: [
            "sh",
            "-c",
            "radio=$(nmcli -t -f WIFI g 2>/dev/null | head -n1); " +
            "echo \"RADIO:$radio\"; " +
            "nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null; " +
            "nmcli -t -f ACTIVE,SSID,SIGNAL dev wifi list --rescan no 2>/dev/null | grep '^yes:' | head -n1 | sed 's/^/WIFI:/'"
        ]
        running: true

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                let wifiOn = true;
                let ethName = "";
                let wifiName = "";
                let sig = 0;

                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (line.startsWith("RADIO:")) {
                        wifiOn = line.slice(6).toLowerCase() === "enabled";
                    } else if (line.startsWith("WIFI:")) {
                        const parts = root.splitNmcliLine(line.slice(5));
                        if (parts.length >= 3) {
                            wifiName = parts[1];
                            sig = parseInt(parts[2], 10) || 0;
                        }
                    } else {
                        const parts = root.splitNmcliLine(line);
                        if (parts.length >= 3 && parts[1] === "connected") {
                            if (parts[0] === "ethernet" && ethName === "") {
                                ethName = parts[2];
                            } else if (parts[0] === "wifi" && wifiName === "") {
                                wifiName = parts[2];
                            }
                        }
                    }
                }

                const connType = ethName !== "" ? "ethernet" : (wifiName !== "" ? "wifi" : "none");
                root.wifiEnabled = wifiOn;
                root.connectionType = connType;
                root.connected = (connType !== "none");
                root.ssid = connType === "ethernet" ? ethName : wifiName;
                root.signal = connType === "wifi" ? sig : 0;
            }
        }
    }

    Process {
        id: scanProc
        command: ["nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list"]
        running: false

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const seen = {};
                const list = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line)
                        continue;
                    const parts = root.splitNmcliLine(line);
                    if (parts.length < 4)
                        continue;
                    const active = parts[0] === "yes";
                    const name = parts[1];
                    const sig = parseInt(parts[2], 10) || 0;
                    const sec = parts.slice(3).join(":");
                    if (!name || seen[name])
                        continue;
                    seen[name] = true;
                    list.push({
                        active: active,
                        ssid: name,
                        signal: sig,
                        secure: sec.length > 0 && sec !== "--"
                    });
                }
                list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal));
                root.networks = list.slice(0, 12);
                root.scanning = false;
            }
        }
        onExited: root.scanning = false
    }
}

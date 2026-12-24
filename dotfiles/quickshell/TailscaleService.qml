pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool available: true
    property string backendState: "NoState" // "Running" | "Stopped" | "Starting" | "NeedsLogin" | "NoState" | "Error"
    property bool connected: false
    property bool busy: false
    property string tailnetName: ""
    property var selfNode: null
    property var peers: []
    property int onlineCount: 0
    property int totalCount: 0
    property var healthWarnings: []
    property string authUrl: ""
    property string statusError: ""
    property string lastError: ""

    readonly property bool hasError: !available || backendState === "Error" || backendState === "NeedsLogin" || activeError.length > 0
    readonly property string activeError: lastError.length > 0 ? lastError : statusError

    property bool _statusHadJson: false
    property string _lastStatusStderr: ""
    property string _pendingAction: ""
    property int _actionExitCode: 0
    property string _actionStdout: ""
    property string _actionStderr: ""

    function stripTrailingDot(s) {
        if (!s)
            return "";
        return s.endsWith(".") ? s.slice(0, -1) : s;
    }

    function pickIpv4(ips) {
        if (!ips || ips.length === 0)
            return "";
        for (let i = 0; i < ips.length; i++) {
            if (ips[i].indexOf(":") === -1)
                return ips[i];
        }
        return ips[0] || "";
    }

    function firstLine(s) {
        if (!s)
            return "";
        const lines = s.trim().split("\n");
        for (let i = 0; i < lines.length; i++) {
            const l = lines[i].trim();
            if (l.length > 0)
                return l;
        }
        return "";
    }

    function clearError() {
        lastError = "";
    }

    function refresh() {
        if (!statusProc.running) {
            _statusHadJson = false;
            _lastStatusStderr = "";
            statusProc.running = true;
        }
    }

    function toggle() {
        if (busy)
            return;

        if (!available) {
            const msg = statusError || "tailscaled is not running or unreachable";
            lastError = msg;
            reportError(msg);
            refresh();
            return;
        }

        if (backendState === "NeedsLogin" && authUrl.length > 0) {
            openAuthUrl();
            return;
        }

        const next = connected ? "down" : "up";
        busy = true;
        lastError = "";
        _pendingAction = next;
        _actionExitCode = 0;
        _actionStdout = "";
        _actionStderr = "";
        actionProc.command = ["tailscale", next];
        actionProc.running = true;
    }

    function copyText(label, value) {
        if (!value || value.length === 0)
            return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", value]);
        OsdService.show({
            icon: "󰅍",
            title: "Copied " + label,
            subtitle: value,
            tone: "accent",
            duration: 1500
        });
    }

    function copyNode(node, preferDns) {
        if (!node)
            return;
        if (preferDns && node.dnsName)
            copyText(node.hostName, node.dnsName);
        else if (node.ipv4)
            copyText(node.hostName, node.ipv4);
    }

    function openAuthUrl() {
        if (!authUrl || authUrl.length === 0)
            return;
        Quickshell.execDetached(["xdg-open", authUrl]);
        ShellState.closeAll();
    }

    function reportError(errMsg) {
        OsdService.show({
            icon: "󰀪",
            title: "Tailscale Error",
            subtitle: firstLine(errMsg),
            tone: "danger",
            duration: 3200
        });
        if (ShellState.activePopup !== "tailscale") {
            Quickshell.execDetached([
                "notify-send",
                "-u", "normal",
                "-a", "Tailscale",
                "Tailscale Error",
                errMsg
            ]);
        }
    }

    function parseStatus(raw) {
        try {
            const data = JSON.parse(raw);
            _statusHadJson = true;

            const state = data.BackendState || "NoState";
            available = true;
            backendState = state;
            connected = (state === "Running");
            statusError = "";
            authUrl = data.AuthURL || "";
            tailnetName = (data.CurrentTailnet && data.CurrentTailnet.Name) ? data.CurrentTailnet.Name : "";

            if (data.Self) {
                selfNode = {
                    hostName: data.Self.HostName || "This device",
                    dnsName: stripTrailingDot(data.Self.DNSName || ""),
                    ipv4: pickIpv4(data.Self.TailscaleIPs)
                };
            } else {
                selfNode = null;
            }

            const peerList = [];
            let online = 0;
            if (data.Peer) {
                const keys = Object.keys(data.Peer);
                for (let i = 0; i < keys.length; i++) {
                    const p = data.Peer[keys[i]];
                    if (!p)
                        continue;
                    const isOnline = p.Online === true;
                    if (isOnline)
                        online++;
                    const dns = stripTrailingDot(p.DNSName || "");
                    const shortDns = dns.indexOf(".") > 0 ? dns.slice(0, dns.indexOf(".")) : dns;
                    peerList.push({
                        hostName: p.HostName || shortDns || "Unknown",
                        dnsName: dns,
                        ipv4: pickIpv4(p.TailscaleIPs),
                        online: isOnline
                    });
                }
            }

            peerList.sort((a, b) => {
                if (a.online !== b.online)
                    return a.online ? -1 : 1;
                return a.hostName.toLowerCase().localeCompare(b.hostName.toLowerCase());
            });

            peers = peerList;
            onlineCount = online;
            totalCount = peerList.length;

            const warnings = [];
            if (Array.isArray(data.Health)) {
                for (let i = 0; i < data.Health.length; i++) {
                    const w = String(data.Health[i] || "").trim();
                    if (w.length > 0)
                        warnings.push(w);
                }
            }
            healthWarnings = warnings;
        } catch (e) {
            _statusHadJson = false;
            statusError = "Failed to parse tailscale status output";
        }
    }

    // Refresh when network connectivity changes
    Connections {
        target: NetworkService
        function onConnectedChanged() {
            refreshSoon.restart();
        }
    }

    // Background poll (30s idle, 5s while popup is open)
    Timer {
        interval: ShellState.activePopup === "tailscale" ? 5000 : 30000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Timer {
        id: refreshSoon
        interval: 1500
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        id: actionDoneTimer
        interval: 50
        repeat: false
        onTriggered: {
            const act = root._pendingAction;
            const code = root._actionExitCode;
            root.busy = false;

            if (code === 0) {
                root.lastError = "";
                OsdService.show({
                    icon: "󰖂",
                    title: act === "up" ? "Tailscale Connected" : "Tailscale Disconnected",
                    subtitle: act === "up" && root.tailnetName ? root.tailnetName : "",
                    tone: act === "up" ? "ok" : "warn",
                    duration: 2000
                });
            } else {
                const detail = root._actionStderr || root._actionStdout || ("tailscale " + act + " failed (exit " + code + ")");
                root.lastError = detail;
                root.reportError(detail);
            }

            root.refresh();
            refreshSoon.restart();
        }
    }

    Process {
        id: statusProc
        command: ["tailscale", "status", "--json"]
        running: true

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (this.text && this.text.trim().length > 0)
                    root.parseStatus(this.text);
            }
        }

        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const err = (this.text || "").trim();
                root._lastStatusStderr = err;
                if (err.length > 0 && !root.available && !root._statusHadJson)
                    root.statusError = err;
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0 && !root._statusHadJson) {
                root.available = false;
                root.backendState = "Error";
                root.connected = false;
                root.tailnetName = "";
                root.selfNode = null;
                root.peers = [];
                root.onlineCount = 0;
                root.totalCount = 0;
                root.healthWarnings = [];
                root.authUrl = "";
                root.statusError = root._lastStatusStderr || ("tailscale status exited with code " + exitCode);
            }
        }
    }

    Process {
        id: actionProc
        running: false

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root._actionStdout = (this.text || "").trim();
            }
        }

        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root._actionStderr = (this.text || "").trim();
            }
        }

        onExited: exitCode => {
            root._actionExitCode = exitCode;
            actionDoneTimer.restart();
        }
    }
}

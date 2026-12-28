pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Scope {
    id: root

    property var monitors: []
    property var workspaces: []
    property bool busy: false
    property string statusText: ""
    property string errorText: ""

    property bool hasSnapshot: snapshotRules.length > 0
    property bool confirmPending: false
    property int confirmSeconds: 0
    property bool identifying: false
    property bool hasSavedConfig: false
    property int topologyRevision: 0
    property int revertRevision: 0

    // Internal queue & snapshot state
    property var snapshotRules: []
    property string lastConnectedSignature: ""
    property var pendingQueue: []
    property bool queueIsRevert: false
    property bool queueHadError: false
    property string queueSuccessMsg: ""

    readonly property string savedConfigPath: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = (xdg && xdg.length > 0) ? xdg : (Quickshell.env("HOME") + "/.config");
        return base + "/hypr/monitors-plugin.lua";
    }

    function safeName(name) {
        return typeof name === "string" && /^[A-Za-z0-9._-]+$/.test(name);
    }

    function resolveLiveMode(mon) {
        if (!mon || (mon.width || 0) <= 0 || (mon.height || 0) <= 0)
            return "preferred";
        const prefix = mon.width + "x" + mon.height + "@";
        const modes = mon.modes || [];
        for (let i = 0; i < modes.length; i++) {
            const m = modes[i];
            if (m.indexOf(prefix) === 0 && (mon.refreshRate || 0) > 0) {
                const rate = parseFloat(m.substring(prefix.length));
                if (!isNaN(rate) && Math.abs(rate - mon.refreshRate) < 0.5)
                    return m;
            }
        }
        return "preferred";
    }

    function resolveDraftResolution(d) {
        let w = (d && d.width > 0) ? d.width : 1920;
        let h = (d && d.height > 0) ? d.height : 1080;
        if (d && typeof d.mode === "string") {
            const m = /^(\d+)x(\d+)/.exec(d.mode);
            if (m) {
                w = parseInt(m[1], 10);
                h = parseInt(m[2], 10);
            }
        }
        return { w: Math.round(w), h: Math.round(h) };
    }

    function _gcd(a, b) {
        let x = Math.abs(Math.round(a));
        let y = Math.abs(Math.round(b));
        while (y !== 0) {
            const t = x % y;
            x = y;
            y = t;
        }
        return x;
    }

    function validScalesFor(width, height, minScale, maxScale) {
        const w = Math.round(Number(width) || 0);
        const h = Math.round(Number(height) || 0);
        if (w <= 0 || h <= 0)
            return [1];
        const minS = (minScale !== undefined && minScale !== null) ? Number(minScale) : 0.5;
        const maxS = (maxScale !== undefined && maxScale !== null) ? Number(maxScale) : 3.0;
        const minK = Math.max(1, Math.ceil(minS * 120 - 1e-6));
        const maxK = Math.floor(maxS * 120 + 1e-6);
        const target = 120 * _gcd(w, h);
        const out = [];
        for (let k = minK; k <= maxK; k++) {
            if (target % k === 0)
                out.push(Math.round((k / 120) * 1000000) / 1000000);
        }
        return out.length > 0 ? out : [1];
    }

    function snapToValidScale(scale, width, height, minScale, maxScale) {
        const candidates = validScalesFor(width, height, minScale, maxScale);
        const s = Number(scale) || 1;
        let best = candidates[0];
        let bestDiff = Math.abs(s - best);
        for (let i = 1; i < candidates.length; i++) {
            const diff = Math.abs(s - candidates[i]);
            if (diff < bestDiff) {
                best = candidates[i];
                bestDiff = diff;
            }
        }
        return best;
    }

    function evaluateScaleInput(raw, width, height) {
        const w = Math.round(Number(width) || 0);
        const h = Math.round(Number(height) || 0);
        const text = String(raw || "").trim().replace(/[×x]$/i, "");
        if (!/^\d+(?:\.\d+)?$/.test(text))
            return { valid: false, error: "Enter a number" };
        const n = Number(text);
        if (!isFinite(n) || n < 0.5 || n > 3.0)
            return { valid: false, error: "Range: 0.5–3.0" };
        const k = Math.round(n * 120);
        if (k < 60 || k > 360)
            return { valid: false, error: "Range: 0.5–3.0" };
        const snapped = Math.round((k / 120) * 1000000) / 1000000;
        if (Math.abs(n - snapped) > 0.0035) {
            if (w > 0 && h > 0) {
                const nearest = snapToValidScale(n, w, h, 0.5, 3.0);
                return { valid: false, error: "Try " + formatScale(nearest) + "×", nearest: nearest };
            }
            return { valid: false, error: "Invalid scale" };
        }
        if (w <= 0 || h <= 0)
            return { valid: true, scale: snapped, lw: 0, lh: 0 };
        if ((120 * w) % k !== 0 || (120 * h) % k !== 0) {
            const nearest = snapToValidScale(n, w, h, 0.5, 3.0);
            return { valid: false, error: "Try " + formatScale(nearest) + "×", nearest: nearest };
        }
        return {
            valid: true,
            scale: snapped,
            lw: (120 * w) / k,
            lh: (120 * h) / k
        };
    }

    function formatScale(s) {
        const n = Math.max(0.5, Math.min(3.0, Number(s) || 1));
        return String(Math.round(n * 1000000) / 1000000);
    }

    function formatScaleLabel(s) {
        const n = Number(s) || 1;
        // Preserve exact 3-decimal scales (e.g. 1.875, 1.125) instead of rounding to 2 decimals.
        if (Math.abs(n * 1000 - Math.round(n * 1000)) < 0.01)
            return String(Math.round(n * 1000) / 1000);
        return String(Math.round(n * 100) / 100);
    }

    function buildRuleFromState(mon) {
        if (!mon || !safeName(mon.name))
            return null;
        if (mon.disabled) {
            return 'hl.monitor({ output = "' + mon.name + '", disabled = true })';
        }
        if (mon.mirroredFrom && mon.mirroredFrom.length > 0 && safeName(mon.mirroredFrom)) {
            return 'hl.monitor({ output = "' + mon.name + '", mirror = "' + mon.mirroredFrom + '" })';
        }
        const mode = resolveLiveMode(mon);
        const x = Math.round(mon.x || 0);
        const y = Math.round(mon.y || 0);
        const scale = formatScale(mon.scale);
        const transform = Math.max(0, Math.min(7, Math.round(mon.transform || 0)));
        const vrr = Math.max(0, Math.min(2, Math.round(mon.vrr || 0)));
        return 'hl.monitor({ output = "' + mon.name
            + '", mode = "' + mode
            + '", position = "' + x + 'x' + y
            + '", scale = ' + scale
            + ', mirror = "", disabled = false'
            + ', transform = ' + transform
            + ', vrr = ' + vrr + ' })';
    }

    function buildRulesFromDrafts(draftList) {
        if (!draftList || draftList.length === 0)
            return [];

        // Track which outputs will be enabled & non-mirrored so mirror targets can be validated
        // (prevents mirror cycles like A -> B and B -> A or mirroring a mirrored output).
        const enabledMap = {};
        const wantsMirror = {};
        for (let i = 0; i < draftList.length; i++) {
            const d = draftList[i];
            if (d && safeName(d.name)) {
                enabledMap[d.name] = !!d.enabled;
                wantsMirror[d.name] = !!(d.enabled && d.mirror && d.mirror.length > 0 && d.mirror !== d.name);
            }
        }
        function canBeMirrorSource(name) {
            return !!enabledMap[name] && !wantsMirror[name];
        }

        // Normalize positions of enabled non-mirrored outputs so bounding box starts at (0, 0).
        let minX = Infinity;
        let minY = Infinity;
        for (let i = 0; i < draftList.length; i++) {
            const d = draftList[i];
            if (!d || !d.enabled)
                continue;
            const validMirror = d.mirror && d.mirror.length > 0 && d.mirror !== d.name && canBeMirrorSource(d.mirror);
            if (validMirror)
                continue;
            if (d.x < minX) minX = d.x;
            if (d.y < minY) minY = d.y;
        }
        if (!isFinite(minX)) minX = 0;
        if (!isFinite(minY)) minY = 0;

        // Hyprland requires extend/disable rules before mirror rules so mirror targets exist.
        const plain = [];
        const mirrors = [];
        for (let i = 0; i < draftList.length; i++) {
            const d = draftList[i];
            if (!d || !safeName(d.name))
                continue;
            if (!d.enabled) {
                plain.push('hl.monitor({ output = "' + d.name + '", disabled = true })');
                continue;
            }
            const target = d.mirror || "";
            if (target.length > 0 && target !== d.name && safeName(target) && canBeMirrorSource(target)) {
                mirrors.push('hl.monitor({ output = "' + d.name + '", mirror = "' + target + '" })');
                continue;
            }
            const mode = (typeof d.mode === "string" && /^[A-Za-z0-9x@.]+$/.test(d.mode)) ? d.mode : "preferred";
            const res = resolveDraftResolution(d);
            const scaleVal = snapToValidScale(d.scale, res.w, res.h, 0.5, 3.0);
            const nx = Math.round((d.x || 0) - minX);
            const ny = Math.round((d.y || 0) - minY);
            const scale = formatScale(scaleVal);
            const transform = Math.max(0, Math.min(7, Math.round(d.transform || 0)));
            const vrr = d.vrrCapable ? Math.max(0, Math.min(2, Math.round(d.vrr || 0))) : 0;
            plain.push(
                'hl.monitor({ output = "' + d.name
                + '", mode = "' + mode
                + '", position = "' + nx + 'x' + ny
                + '", scale = ' + scale
                + ', mirror = "", disabled = false'
                + ', transform = ' + transform
                + ', vrr = ' + vrr + ' })'
            );
        }
        return plain.concat(mirrors);
    }

    function takeSnapshotIfNeeded() {
        if (confirmPending && snapshotRules.length > 0)
            return;
        const plain = [];
        const mirrors = [];
        for (let i = 0; i < monitors.length; i++) {
            const mon = monitors[i];
            const rule = buildRuleFromState(mon);
            if (!rule)
                continue;
            if (!mon.disabled && mon.mirroredFrom && mon.mirroredFrom.length > 0) {
                mirrors.push(rule);
            } else {
                plain.push(rule);
            }
        }
        snapshotRules = plain.concat(mirrors);
    }

    function applyDrafts(draftList) {
        if (busy)
            return;
        // Guardrail: never allow disabling all connected displays.
        let enabledCount = 0;
        for (let i = 0; i < draftList.length; i++) {
            if (draftList[i] && draftList[i].enabled)
                enabledCount++;
        }
        if (enabledCount === 0) {
            errorText = "At least one monitor must remain enabled.";
            return;
        }

        const rules = buildRulesFromDrafts(draftList);
        if (rules.length === 0)
            return;

        takeSnapshotIfNeeded();
        errorText = "";
        statusText = "Applying monitor layout…";
        startRuleQueue(rules, false, "Applied (runtime only)");
    }

    function revert() {
        confirmTimer.stop();
        confirmPending = false;
        confirmSeconds = 0;
        if (snapshotRules.length === 0) {
            statusText = "Nothing to revert";
            return;
        }
        const rules = snapshotRules.slice();
        snapshotRules = [];
        revertRevision++;
        errorText = "";
        statusText = "Reverting monitor layout…";
        startRuleQueue(rules, true, "Reverted to previous layout");
    }

    function keepChanges() {
        confirmTimer.stop();
        confirmPending = false;
        confirmSeconds = 0;
        statusText = "Layout kept (runtime only)";
    }

    function startRuleQueue(rules, isRevert, successMsg) {
        pendingQueue = rules.slice();
        queueIsRevert = isRevert;
        queueHadError = false;
        queueSuccessMsg = successMsg;
        busy = true;
        runNextRule();
    }

    function runNextRule() {
        if (pendingQueue.length === 0) {
            busy = false;
            if (!queueHadError) {
                statusText = queueSuccessMsg;
                if (!queueIsRevert && snapshotRules.length > 0) {
                    confirmSeconds = 15;
                    confirmPending = true;
                    confirmTimer.restart();
                }
            }
            scheduleRefresh();
            return;
        }
        const nextSnippet = pendingQueue.shift();
        evalProc.stdOut = "";
        evalProc.errOut = "";
        evalProc.lastExitCode = 0;
        evalProc.command = ["hyprctl", "eval", nextSnippet];
        evalProc.running = true;
    }

    function generateLuaConfig(draftList) {
        const rules = buildRulesFromDrafts(draftList);
        if (rules.length === 0)
            return "";
        return "-- Generated by Quickshell Monitor Manager.\n" + rules.join("\n");
    }

    function saveToDisk(draftList) {
        const content = generateLuaConfig(draftList);
        if (!content) {
            errorText = "Nothing to save.";
            return;
        }
        errorText = "";
        saveProc.command = [
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && tmp="$1.tmp" && printf "%s\\n" "$2" > "$tmp" && mv "$tmp" "$1"',
            "_", savedConfigPath, content
        ];
        saveProc.running = true;
    }

    function clearSavedConfig() {
        errorText = "";
        clearSavedProc.command = ["rm", "-f", savedConfigPath];
        clearSavedProc.running = true;
    }

    function copyLua(draftList) {
        const content = generateLuaConfig(draftList);
        if (!content)
            return;
        copyProc.command = ["sh", "-c", 'printf "%s\\n" "$1" | wl-copy', "_", content];
        copyProc.running = true;
    }

    function moveWorkspace(wsId, monitorName) {
        const id = parseInt(wsId, 10);
        if (isNaN(id) || !safeName(monitorName))
            return;
        Hyprland.dispatch('hl.dsp.workspace.move({ workspace = ' + id + ', monitor = "' + monitorName + '" })');
        statusText = "Moved workspace " + id + " → " + monitorName;
        scheduleRefresh();
    }

    function moveAllWorkspacesTo(monitorName) {
        if (!safeName(monitorName))
            return;
        let moved = 0;
        for (let i = 0; i < workspaces.length; i++) {
            const w = workspaces[i];
            if (w && w.id > 0 && w.monitor !== monitorName) {
                Hyprland.dispatch('hl.dsp.workspace.move({ workspace = ' + w.id + ', monitor = "' + monitorName + '" })');
                moved++;
            }
        }
        statusText = moved > 0
            ? ("Moved " + moved + " workspace" + (moved === 1 ? "" : "s") + " → " + monitorName)
            : ("All workspaces already on " + monitorName);
        scheduleRefresh();
    }

    function triggerIdentify() {
        identifying = true;
        identifyTimer.restart();
    }

    function refresh(includeSaved) {
        if (!monitorsProc.running)
            monitorsProc.running = true;
        if (!workspacesProc.running)
            workspacesProc.running = true;
        if (includeSaved)
            checkSaved();
    }

    function checkSaved() {
        if (!checkSavedProc.running)
            checkSavedProc.running = true;
    }

    function scheduleRefresh() {
        refreshDebounce.restart();
    }

    // Event-driven Hyprland IPC listener (only polls hyprctl when relevant)
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (!event || !event.name)
                return;
            const n = event.name;
            if (n === "monitoradded" || n === "monitoraddedv2"
                    || n === "monitorremoved" || n === "monitorremovedv2") {
                // Physical topology check happens in monitorsProc using the connected output
                // name set, so disabling/re-enabling a monitor won't wipe the revert countdown.
                root.topologyRevision++;
                if (ShellState.activePopup === "monitors" || root.confirmPending)
                    root.scheduleRefresh();
            } else if (ShellState.activePopup === "monitors"
                    && (n === "configreloaded" || n === "focusedmon"
                        || n === "workspace" || n === "workspacev2"
                        || n === "createworkspace" || n === "destroyworkspace"
                        || n === "moveworkspace" || n === "moveworkspacev2")) {
                root.scheduleRefresh();
            }
        }
    }

    Timer {
        id: refreshDebounce
        interval: 150
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        id: confirmTimer
        interval: 1000
        repeat: true
        onTriggered: {
            if (root.confirmSeconds > 1) {
                root.confirmSeconds--;
            } else {
                root.revert();
            }
        }
    }

    Timer {
        id: identifyTimer
        interval: 2500
        repeat: false
        onTriggered: root.identifying = false
    }

    // Fetch monitors via `hyprctl monitors all -j`
    Process {
        id: monitorsProc
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = JSON.parse(this.text || "[]");
                    if (!Array.isArray(raw))
                        return;
                    const idToName = {};
                    for (let i = 0; i < raw.length; i++) {
                        const m = raw[i];
                        if (m && typeof m.name === "string" && m.id !== undefined && m.id !== null)
                            idToName[String(m.id)] = m.name;
                    }
                    const list = [];
                    for (let i = 0; i < raw.length; i++) {
                        const m = raw[i];
                        if (!m || typeof m.name !== "string")
                            continue;
                        const modes = [];
                        if (Array.isArray(m.availableModes)) {
                            for (let j = 0; j < m.availableModes.length; j++) {
                                const s = m.availableModes[j];
                                if (typeof s === "string")
                                    modes.push(s.replace(/Hz$/, ""));
                            }
                        }
                        const mirrorKey = (m.mirrorOf !== undefined && m.mirrorOf !== null) ? String(m.mirrorOf) : "none";
                        const mirrorName = (mirrorKey !== "none" && idToName[mirrorKey]) ? idToName[mirrorKey] : "";
                        const vrrVal = typeof m.vrr === "number" ? m.vrr : (m.vrr ? 1 : 0);
                        const vrrCapable = !!(m.hardwareDetails && m.hardwareDetails.vrrCapable);
                        list.push({
                            id: m.id,
                            name: m.name,
                            description: m.description || "",
                            make: m.make || "",
                            model: m.model || "",
                            serial: m.serial || "",
                            width: m.width || 0,
                            height: m.height || 0,
                            refreshRate: m.refreshRate || 0,
                            x: m.x || 0,
                            y: m.y || 0,
                            scale: m.scale || 1,
                            transform: m.transform || 0,
                            vrr: vrrVal,
                            vrrCapable: vrrCapable,
                            disabled: m.disabled === true,
                            focused: m.focused === true,
                            mirroredFrom: mirrorName,
                            modes: modes
                        });
                    }
                    // Only invalidate snapshot/countdown if the physically connected output set
                    // actually changed (disabling a monitor keeps it in `monitors all -j`).
                    const sig = list.map(m => m.name).sort().join(",");
                    if (root.lastConnectedSignature.length > 0 && sig !== root.lastConnectedSignature) {
                        confirmTimer.stop();
                        root.confirmPending = false;
                        root.confirmSeconds = 0;
                        root.snapshotRules = [];
                    }
                    root.lastConnectedSignature = sig;
                    root.monitors = list;
                } catch (e) {
                    root.errorText = "Failed to parse monitors: " + e;
                }
            }
        }
    }

    // Fetch workspaces via `hyprctl workspaces -j`
    Process {
        id: workspacesProc
        command: ["hyprctl", "workspaces", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = JSON.parse(this.text || "[]");
                    if (!Array.isArray(raw))
                        return;
                    const ws = [];
                    for (let i = 0; i < raw.length; i++) {
                        const w = raw[i];
                        if (w && typeof w.id === "number" && w.id > 0) {
                            ws.push({
                                id: w.id,
                                name: w.name || String(w.id),
                                monitor: w.monitor || ""
                            });
                        }
                    }
                    ws.sort((a, b) => a.id - b.id);
                    root.workspaces = ws;
                } catch (e) {
                    // Non-fatal
                }
            }
        }
    }

    // Check if saved config exists
    Process {
        id: checkSavedProc
        command: ["test", "-f", root.savedConfigPath]
        onExited: code => {
            root.hasSavedConfig = (code === 0);
        }
    }

    // Sequential `hyprctl eval` runner (short settle timer lets StdioCollector drain)
    Timer {
        id: evalDoneTimer
        interval: 50
        repeat: false
        onTriggered: {
            if (evalProc.lastExitCode !== 0) {
                const detail = [evalProc.errOut, evalProc.stdOut].filter(s => s.length > 0).join(" ");
                root.queueHadError = true;
                root.errorText = "Apply failed" + (detail ? (": " + detail) : "");
                root.pendingQueue = [];
                root.busy = false;
                root.scheduleRefresh();
                return;
            }
            root.runNextRule();
        }
    }

    Process {
        id: evalProc
        property int lastExitCode: 0
        property string stdOut: ""
        property string errOut: ""
        stdout: StdioCollector {
            onStreamFinished: evalProc.stdOut = (this.text || "").trim()
        }
        stderr: StdioCollector {
            onStreamFinished: evalProc.errOut = (this.text || "").trim()
        }
        onExited: code => {
            evalProc.lastExitCode = code;
            evalDoneTimer.restart();
        }
    }

    Process {
        id: saveProc
        onExited: code => {
            if (code === 0) {
                root.hasSavedConfig = true;
                root.statusText = "Saved to ~/.config/hypr/monitors-plugin.lua";
            } else {
                root.errorText = "Failed to save monitors-plugin.lua";
            }
        }
    }

    Process {
        id: clearSavedProc
        onExited: code => {
            if (code === 0) {
                root.hasSavedConfig = false;
                root.statusText = "Removed saved monitors-plugin.lua";
            } else {
                root.errorText = "Failed to remove saved config";
            }
        }
    }

    Process {
        id: copyProc
        onExited: code => {
            if (code === 0) {
                root.statusText = "Copied Lua config to clipboard";
            } else {
                root.errorText = "Failed to copy to clipboard";
            }
        }
    }

    Component.onCompleted: checkSaved()
}

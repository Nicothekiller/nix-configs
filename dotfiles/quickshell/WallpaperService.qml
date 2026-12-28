pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property var wallpapers: []
    property string currentPath: ""
    readonly property string currentUrl: toFileUrl(currentPath)
    property int intervalMs: 1800000 // 30 minutes

    function toFileUrl(path) {
        if (!path || path === "")
            return "";
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function reload() {
        scanProc.running = false;
        scanProc.running = true;
    }

    function setWallpaper(path) {
        if (!path || path === "")
            return;
        currentPath = path;
        cycleTimer.restart();
    }

    function nextRandom() {
        if (wallpapers.length === 0)
            return;
        if (wallpapers.length === 1) {
            currentPath = wallpapers[0];
            return;
        }
        let next = currentPath;
        let tries = 0;
        while (next === currentPath && tries < 10) {
            const idx = Math.floor(Math.random() * wallpapers.length);
            next = wallpapers[idx];
            tries++;
        }
        currentPath = next;
        cycleTimer.restart();
    }

    function applyMatugen(path) {
        if (!path || path === "")
            return;
        matugenProc.running = false;
        matugenProc.command = [
            "sh",
            "-c",
            "mkdir -p \"$HOME/.cache/quickshell\" \"$HOME/.config/gtk-3.0\" \"$HOME/.config/gtk-4.0\" \"$HOME/.config/qt5ct/colors\" \"$HOME/.config/qt6ct/colors\" \"$HOME/.local/share/color-schemes\" && matugen image \"$1\" -m dark -t scheme-fidelity --source-color-index 0",
            "--",
            path
        ];
        matugenProc.running = true;
    }

    onCurrentPathChanged: {
        if (currentPath && currentPath !== "")
            matugenDebounce.restart();
    }

    Timer {
        id: matugenDebounce
        interval: 350
        repeat: false
        onTriggered: root.applyMatugen(root.currentPath)
    }

    Process {
        id: matugenProc
        running: false
    }

    Process {
        id: scanProc
        command: [
            "sh",
            "-c",
            "find -L \"$HOME/.config/wallpapers\" -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | sort"
        ]
        running: true

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const lines = text.split("\n").map(s => s.trim()).filter(s => s.length > 0);
                root.wallpapers = lines;
                if (lines.length > 0 && (root.currentPath === "" || lines.indexOf(root.currentPath) === -1)) {
                    root.nextRandom();
                }
            }
        }
    }

    Timer {
        id: cycleTimer
        interval: root.intervalMs
        repeat: true
        running: true
        onTriggered: root.nextRandom()
    }
}

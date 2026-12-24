pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property var entries: []
    property bool loading: false

    function refresh() {
        if (listProc.running)
            return;
        loading = true;
        listProc.running = true;
    }

    function copyEntry(id) {
        Quickshell.execDetached([
            "sh",
            "-c",
            "cliphist decode \"$1\" | wl-copy",
            "_",
            String(id)
        ]);
    }

    function deleteEntry(rawLine) {
        if (deleteProc.running)
            return;
        deleteProc.command = [
            "sh",
            "-c",
            "printf '%s\\n' \"$1\" | cliphist delete",
            "_",
            rawLine
        ];
        deleteProc.running = true;
    }

    function wipe() {
        if (wipeProc.running)
            return;
        wipeProc.running = true;
    }

    Process {
        id: listProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n");
                const parsed = [];
                const limit = Math.min(lines.length, 100);
                for (let i = 0; i < limit; i++) {
                    const line = lines[i];
                    if (!line)
                        continue;
                    const tab = line.indexOf("\t");
                    if (tab <= 0)
                        continue;
                    const id = line.slice(0, tab);
                    const preview = line.slice(tab + 1);
                    const isImage = preview.indexOf("[[ binary data ") === 0;
                    parsed.push({
                        id: id,
                        preview: preview,
                        isImage: isImage,
                        raw: line
                    });
                }
                root.entries = parsed;
                root.loading = false;
            }
        }
        onExited: root.loading = false
    }

    Process {
        id: deleteProc
        onExited: root.refresh()
    }

    Process {
        id: wipeProc
        command: ["cliphist", "wipe"]
        onExited: {
            root.entries = [];
        }
    }
}

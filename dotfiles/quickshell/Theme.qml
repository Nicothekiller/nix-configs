pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property color bg: "#d9111116"
    property color bgSolid: "#111116"
    property color surface: "#eb181820"
    property color surfaceAlt: "#22222d"
    property color surfaceHover: "#2c2c3a"
    property color border: "#323244"
    property color borderSubtle: "#242432"

    property color text: "#e6e8f0"
    property color textMuted: "#8e93a8"
    property color textDim: "#64697d"

    property color accent: "#89b4fa"
    property color accentBg: "#2889b4fa"
    property color accentText: "#111116"

    property color ok: "#a6e3a1"
    property color warn: "#f9e2af"
    property color danger: "#f38ba8"
    property color dangerBg: "#28f38ba8"

    readonly property string fontSans: "Noto Sans"
    readonly property string fontMono: "JetBrainsMono Nerd Font"

    readonly property int barHeight: 38
    readonly property int radiusSm: 6
    readonly property int radiusMd: 10
    readonly property int radiusLg: 14

    function applyPalette(raw) {
        if (!raw || raw.trim().length === 0)
            return;
        try {
            const p = JSON.parse(raw);
            if (p.bg) bg = p.bg;
            if (p.bgSolid) bgSolid = p.bgSolid;
            if (p.surface) surface = p.surface;
            if (p.surfaceAlt) surfaceAlt = p.surfaceAlt;
            if (p.surfaceHover) surfaceHover = p.surfaceHover;
            if (p.border) border = p.border;
            if (p.borderSubtle) borderSubtle = p.borderSubtle;
            if (p.text) text = p.text;
            if (p.textMuted) textMuted = p.textMuted;
            if (p.textDim) textDim = p.textDim;
            if (p.accent) accent = p.accent;
            if (p.accentBg) accentBg = p.accentBg;
            if (p.accentText) accentText = p.accentText;
            if (p.ok) ok = p.ok;
            if (p.warn) warn = p.warn;
            if (p.danger) danger = p.danger;
            if (p.dangerBg) dangerBg = p.dangerBg;
        } catch (e) {
            console.warn("Theme: failed to parse matugen palette:", e);
        }
    }

    FileView {
        id: paletteFile
        path: Quickshell.env("HOME") + "/.cache/quickshell/colors.json"
        watchChanges: true
        onLoaded: root.applyPalette(text())
        onFileChanged: reload()
    }
}

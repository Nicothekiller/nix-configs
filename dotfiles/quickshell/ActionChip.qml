import QtQuick

Rectangle {
    id: root

    property string text: ""
    property bool active: false
    property string variant: "default" // "default" | "primary" | "danger" | "ghost"
    property bool mono: false
    property int fontSize: 11
    property int padX: 14
    property int chipHeight: 28
    property bool bold: variant === "primary"
    property bool mutedText: false
    signal clicked()

    implicitWidth: label.implicitWidth + padX
    implicitHeight: chipHeight
    radius: Theme.radiusSm

    color: {
        if (variant === "primary")
            return Theme.accent;
        if (variant === "danger")
            return active || area.containsMouse ? Theme.dangerBg : Theme.surfaceAlt;
        if (variant === "ghost")
            return active ? Theme.accentBg : (area.containsMouse ? Theme.surfaceHover : "transparent");
        if (active)
            return Theme.accentBg;
        return area.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt;
    }

    opacity: !enabled ? 0.5 : (variant === "primary" && area.containsMouse ? 0.9 : 1.0)

    border.width: variant === "primary" || (variant === "ghost" && !active) ? 0 : 1
    border.color: {
        if (variant === "danger")
            return active || area.containsMouse ? Theme.danger : Theme.border;
        if (active)
            return Theme.accent;
        return Theme.border;
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        font.family: root.mono ? Theme.fontMono : Theme.fontSans
        font.pixelSize: root.fontSize
        font.bold: root.bold
        color: {
            if (root.variant === "primary")
                return Theme.accentText;
            if (root.variant === "danger")
                return root.active || area.containsMouse ? Theme.danger : Theme.textMuted;
            if (root.active)
                return Theme.accent;
            return root.mutedText ? Theme.textMuted : Theme.text;
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ForbiddenCursor
        onClicked: root.clicked()
    }
}

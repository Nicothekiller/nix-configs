import QtQuick

Item {
    id: root

    property real value: 0 // 0.0 .. 1.0
    property bool interactive: true
    property bool showThumb: interactive
    property int trackHeight: 6
    property int thumbSize: 14
    property color trackColor: Theme.surfaceAlt
    property color fillColor: Theme.accent
    property color thumbColor: Theme.text
    signal moved(real newValue)

    readonly property real clamped: Math.max(0, Math.min(1, value))

    implicitHeight: Math.max(thumbSize + 4, trackHeight + 10)

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.trackHeight
        radius: Math.ceil(root.trackHeight / 2)
        color: root.trackColor

        Rectangle {
            width: root.clamped * track.width
            height: parent.height
            radius: track.radius
            color: root.fillColor
        }
    }

    Rectangle {
        visible: root.showThumb
        width: root.thumbSize
        height: root.thumbSize
        radius: root.thumbSize / 2
        y: (parent.height - height) / 2
        x: root.clamped * (parent.width - width)
        color: root.thumbColor
        border.width: 2
        border.color: Theme.bgSolid
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

        function emitAt(mx) {
            if (!root.interactive || width <= 0)
                return;
            root.moved(Math.max(0, Math.min(1, mx / width)));
        }

        onPressed: mouse => emitAt(mouse.x)
        onPositionChanged: mouse => {
            if (pressed)
                emitAt(mouse.x);
        }
    }
}

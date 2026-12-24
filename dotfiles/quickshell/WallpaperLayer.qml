import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "quickshell-wallpaper"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: Theme.bgSolid

    property bool showFirst: true
    property string firstSource: ""
    property string secondSource: ""

    function toFileUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function applySource(path) {
        if (!path || path === "")
            return;
        const url = toFileUrl(path);
        if (firstSource === "" && secondSource === "") {
            firstSource = url;
            showFirst = true;
            return;
        }
        if (showFirst) {
            if (firstSource === url)
                return;
            secondSource = url;
            showFirst = false;
        } else {
            if (secondSource === url)
                return;
            firstSource = url;
            showFirst = true;
        }
    }

    Component.onCompleted: applySource(WallpaperService.currentPath)

    Connections {
        target: WallpaperService
        function onCurrentPathChanged() {
            root.applySource(WallpaperService.currentPath);
        }
    }

    Image {
        anchors.fill: parent
        source: root.firstSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        opacity: root.showFirst ? 1.0 : 0.0
        Behavior on opacity {
            NumberAnimation {
                duration: 500
                easing.type: Easing.InOutCubic
            }
        }
    }

    Image {
        anchors.fill: parent
        source: root.secondSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        opacity: root.showFirst ? 0.0 : 1.0
        Behavior on opacity {
            NumberAnimation {
                duration: 500
                easing.type: Easing.InOutCubic
            }
        }
    }
}

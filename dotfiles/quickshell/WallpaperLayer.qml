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
    property string pendingSlot: "" // "first" | "second" | ""

    function applyUrl(url) {
        if (!url || url === "")
            return;
        if (firstSource === "" && secondSource === "") {
            firstSource = url;
            showFirst = true;
            pendingSlot = "";
            return;
        }
        if (showFirst) {
            if (firstSource === url)
                return;
            pendingSlot = "second";
            secondSource = url;
            if (secondImg.status === Image.Ready) {
                showFirst = false;
                pendingSlot = "";
            }
        } else {
            if (secondSource === url)
                return;
            pendingSlot = "first";
            firstSource = url;
            if (firstImg.status === Image.Ready) {
                showFirst = true;
                pendingSlot = "";
            }
        }
    }

    Component.onCompleted: applyUrl(WallpaperService.currentUrl)

    Connections {
        target: WallpaperService
        function onCurrentUrlChanged() {
            root.applyUrl(WallpaperService.currentUrl);
        }
    }

    Image {
        id: firstImg
        anchors.fill: parent
        source: root.firstSource
        sourceSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        opacity: root.showFirst ? 1.0 : 0.0

        onStatusChanged: {
            if (status === Image.Ready && root.pendingSlot === "first") {
                root.showFirst = true;
                root.pendingSlot = "";
            }
        }

        onOpacityChanged: {
            if (opacity === 0.0 && !root.showFirst && root.pendingSlot !== "first")
                root.firstSource = "";
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 500
                easing.type: Easing.InOutCubic
            }
        }
    }

    Image {
        id: secondImg
        anchors.fill: parent
        source: root.secondSource
        sourceSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        opacity: root.showFirst ? 0.0 : 1.0

        onStatusChanged: {
            if (status === Image.Ready && root.pendingSlot === "second") {
                root.showFirst = false;
                root.pendingSlot = "";
            }
        }

        onOpacityChanged: {
            if (opacity === 0.0 && root.showFirst && root.pendingSlot !== "second")
                root.secondSource = "";
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 500
                easing.type: Easing.InOutCubic
            }
        }
    }
}

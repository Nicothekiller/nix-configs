import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam

Scope {
    id: root

    property string errorText: ""
    property bool submitting: false
    readonly property string username: Quickshell.env("USER") || "nic"

    function toFileUrl(path) {
        if (!path || path === "")
            return "";
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function submitPassword(pass) {
        if (submitting || !pam.responseRequired)
            return;
        errorText = "";
        submitting = true;
        pam.respond(pass);
    }

    function syncLockFile(isLocked) {
        if (isLocked) {
            Quickshell.execDetached(["sh", "-c", "touch \"$XDG_RUNTIME_DIR/quickshell-locked\""]);
        } else {
            Quickshell.execDetached(["sh", "-c", "rm -f \"$XDG_RUNTIME_DIR/quickshell-locked\""]);
        }
    }

    Component.onCompleted: syncLockFile(ShellState.locked)
    Component.onDestruction: syncLockFile(false)

    Connections {
        target: ShellState
        function onLockedChanged() {
            root.syncLockFile(ShellState.locked);
            if (ShellState.locked) {
                root.errorText = "";
                root.submitting = false;
                pam.start();
            } else {
                pam.abort();
            }
        }
    }

    PamContext {
        id: pam
        config: "quickshell"
        user: root.username

        onCompleted: result => {
            root.submitting = false;
            if (result === PamResult.Success) {
                root.errorText = "";
                ShellState.locked = false;
            } else {
                root.errorText = "Incorrect password";
                if (ShellState.locked) {
                    pam.start();
                }
            }
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    WlSessionLock {
        id: sessionLock
        locked: ShellState.locked

        WlSessionLockSurface {
            color: Theme.bgSolid

            // Current wallpaper backdrop
            Image {
                anchors.fill: parent
                source: root.toFileUrl(WallpaperService.currentPath)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
            }

            // Dark scrim for readability
            Rectangle {
                anchors.fill: parent
                color: "#a60c0c11"
            }

            Column {
                anchors.centerIn: parent
                spacing: 28
                width: 340

                // Time & Date
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        font.family: Theme.fontMono
                        font.pixelSize: 56
                        font.weight: Font.Light
                        color: Theme.text
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
                        font.family: Theme.fontSans
                        font.pixelSize: 14
                        color: Theme.textMuted
                    }
                }

                // Unlock Card
                Rectangle {
                    width: parent.width
                    implicitHeight: cardCol.implicitHeight + 36
                    radius: Theme.radiusLg
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 18
                        spacing: 12

                        // Username label
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            Text {
                                text: "󰀄"
                                font.family: Theme.fontMono
                                font.pixelSize: 14
                                color: Theme.accent
                            }

                            Text {
                                text: root.username
                                font.family: Theme.fontSans
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: Theme.text
                            }
                        }

                        // Password input
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 8
                            color: Theme.surfaceAlt
                            border.width: 1
                            border.color: passInput.activeFocus ? Theme.accent : Theme.border

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8

                                Text {
                                    text: "󰌾"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 14
                                    color: Theme.textMuted
                                }

                                TextInput {
                                    id: passInput
                                    Layout.fillWidth: true
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 13
                                    echoMode: TextInput.Password
                                    passwordCharacter: "•"
                                    selectByMouse: true
                                    enabled: !root.submitting
                                    focus: true

                                    Component.onCompleted: forceActiveFocus()

                                    onAccepted: {
                                        const p = text;
                                        text = "";
                                        root.submitPassword(p);
                                    }

                                    Text {
                                        visible: passInput.text.length === 0
                                        text: "Password"
                                        color: Theme.textDim
                                        font.family: Theme.fontSans
                                        font.pixelSize: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }

                        Connections {
                            target: root
                            function onSubmittingChanged() {
                                if (!root.submitting && ShellState.locked) {
                                    passInput.forceActiveFocus();
                                }
                            }
                        }

                        // Error message
                        Text {
                            visible: root.errorText.length > 0
                            Layout.fillWidth: true
                            text: root.errorText
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.danger
                        }

                        // Unlock button
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 8
                            color: root.submitting
                                ? Theme.surfaceHover
                                : (unlockArea.containsMouse ? Theme.text : Theme.accent)

                            Text {
                                anchors.centerIn: parent
                                text: root.submitting ? "Unlocking..." : "Unlock"
                                font.family: Theme.fontSans
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.accentText
                            }

                            MouseArea {
                                id: unlockArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: !root.submitting
                                onClicked: {
                                    const p = passInput.text;
                                    passInput.text = "";
                                    root.submitPassword(p);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

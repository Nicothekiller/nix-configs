import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    property string pendingPassword: ""
    property bool authenticating: false
    property string errorText: ""
    readonly property string wallpaperPath: Quickshell.env("GREETER_WALLPAPER") || ""

    function submitLogin(user, pass) {
        if (authenticating)
            return;
        const u = user.trim();
        if (u.length === 0) {
            errorText = "Enter a username";
            return;
        }
        errorText = "";
        authenticating = true;
        pendingPassword = pass;
        Greetd.createSession(u);
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error) {
                root.errorText = message || "Authentication error";
                root.authenticating = false;
                root.pendingPassword = "";
                return;
            }
            if (responseRequired) {
                Greetd.respond(root.pendingPassword);
                root.pendingPassword = "";
            }
        }

        function onAuthFailure(message) {
            root.errorText = message && message.length > 0 ? message : "Incorrect password";
            root.authenticating = false;
            root.pendingPassword = "";
            Greetd.cancelSession();
        }

        function onError(error) {
            root.errorText = error && error.length > 0 ? error : "Greetd error";
            root.authenticating = false;
            root.pendingPassword = "";
        }

        function onReadyToLaunch() {
            Greetd.launch(["/run/current-system/sw/bin/uwsm", "start", "--", "hyprland-uwsm.desktop"]);
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-greeter"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: "#0e0e13"

            // Wallpaper backdrop
            Image {
                anchors.fill: parent
                source: root.wallpaperPath
                    ? ("file://" + root.wallpaperPath.split("/").map(encodeURIComponent).join("/"))
                    : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
            }

            // Dark scrim for readability
            Rectangle {
                anchors.fill: parent
                color: "#990c0c11"
            }

            // Clock + Login Card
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
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 56
                        font.weight: Font.Light
                        color: "#e6e8f0"
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                        color: "#a6adc8"
                    }
                }

                // Login Card
                Rectangle {
                    width: parent.width
                    implicitHeight: cardCol.implicitHeight + 36
                    radius: 14
                    color: "#e016161e"
                    border.width: 1
                    border.color: "#323244"

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 18
                        spacing: 12

                        // Username input
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 8
                            color: "#22222d"
                            border.width: 1
                            border.color: userInput.activeFocus ? "#89b4fa" : "#323244"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8

                                Text {
                                    text: "󰀄"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    color: "#8e93a8"
                                }

                                TextInput {
                                    id: userInput
                                    Layout.fillWidth: true
                                    text: "nic"
                                    color: "#e6e8f0"
                                    font.family: "Noto Sans"
                                    font.pixelSize: 13
                                    selectByMouse: true
                                    enabled: !root.authenticating
                                    onAccepted: passInput.forceActiveFocus()
                                }
                            }
                        }

                        // Password input
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 8
                            color: "#22222d"
                            border.width: 1
                            border.color: passInput.activeFocus ? "#89b4fa" : "#323244"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8

                                Text {
                                    text: "󰌾"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    color: "#8e93a8"
                                }

                                TextInput {
                                    id: passInput
                                    Layout.fillWidth: true
                                    color: "#e6e8f0"
                                    font.family: "Noto Sans"
                                    font.pixelSize: 13
                                    echoMode: TextInput.Password
                                    passwordCharacter: "•"
                                    selectByMouse: true
                                    enabled: !root.authenticating
                                    focus: true

                                    Component.onCompleted: forceActiveFocus()

                                    onAccepted: root.submitLogin(userInput.text, passInput.text)

                                    Text {
                                        visible: passInput.text.length === 0
                                        text: "Password"
                                        color: "#64697d"
                                        font.family: "Noto Sans"
                                        font.pixelSize: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }

                        // Clear password on auth failure
                        Connections {
                            target: root
                            function onAuthenticatingChanged() {
                                if (!root.authenticating && root.errorText.length > 0) {
                                    passInput.text = "";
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
                            font.family: "Noto Sans"
                            font.pixelSize: 11
                            color: "#f38ba8"
                        }

                        // Submit button
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 8
                            color: root.authenticating
                                ? "#45475a"
                                : (loginBtn.containsMouse ? "#9ec3fc" : "#89b4fa")

                            Text {
                                anchors.centerIn: parent
                                text: root.authenticating ? "Signing in..." : "Sign In"
                                font.family: "Noto Sans"
                                font.pixelSize: 13
                                font.bold: true
                                color: "#111116"
                            }

                            MouseArea {
                                id: loginBtn
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: !root.authenticating
                                onClicked: root.submitLogin(userInput.text, passInput.text)
                            }
                        }
                    }
                }
            }

            // Bottom-right power controls
            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 20
                spacing: 8

                Repeater {
                    model: [
                        { label: "Reboot", icon: "󰜉", cmd: ["systemctl", "reboot"] },
                        { label: "Power Off", icon: "󰐥", cmd: ["systemctl", "poweroff"] }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: pRow.implicitWidth + 18
                        implicitHeight: 32
                        radius: 8
                        color: pArea.containsMouse ? "#cc2c2c3a" : "#b316161e"
                        border.width: 1
                        border.color: "#323244"

                        Row {
                            id: pRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: modelData.icon
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                                color: "#e6e8f0"
                            }

                            Text {
                                text: modelData.label
                                font.family: "Noto Sans"
                                font.pixelSize: 11
                                color: "#a6adc8"
                            }
                        }

                        MouseArea {
                            id: pArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(modelData.cmd)
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: root

    readonly property var flow: PolkitService.flow
    readonly property bool responseRequired: flow ? flow.isResponseRequired : false
    readonly property bool responseVisible: flow ? flow.responseVisible : false
    readonly property string rawPrompt: flow ? (flow.inputPrompt || "") : ""
    readonly property string cleanPrompt: rawPrompt.replace(/[:\s]+$/, "") || "Password"
    readonly property string supplementaryMsg: flow ? (flow.supplementaryMessage || "") : ""
    readonly property bool supplementaryError: flow ? flow.supplementaryIsError : false
    readonly property var identityList: (flow && flow.identities) ? flow.identities : []
    readonly property string selectedName: (flow && flow.selectedIdentity)
        ? (flow.selectedIdentity.displayName || "")
        : ""
    readonly property string iconUrl: (flow && flow.iconName && flow.iconName.length > 0)
        ? Quickshell.iconPath(flow.iconName, true)
        : ""

    property bool showAuthError: false
    property bool submitting: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-polkit"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    function focusInput() {
        Qt.callLater(() => {
            if (root.responseRequired && responseInput.visible && responseInput.enabled)
                responseInput.forceActiveFocus();
            else
                dialogRoot.forceActiveFocus();
        });
    }

    function clearInput() {
        responseInput.text = "";
    }

    function submitCurrent() {
        if (!root.responseRequired || root.submitting)
            return;
        const value = responseInput.text;
        responseInput.text = "";
        root.showAuthError = false;
        root.submitting = true;
        PolkitService.submit(value);
    }

    Component.onCompleted: focusInput()
    Component.onDestruction: clearInput()
    onBackingWindowVisibleChanged: {
        if (backingWindowVisible)
            focusInput();
    }
    onFlowChanged: focusInput()
    onSubmittingChanged: {
        if (!submitting && responseRequired)
            focusInput();
    }

    Connections {
        target: root.flow

        function onIsResponseRequiredChanged() {
            if (root.responseRequired) {
                root.submitting = false;
                root.focusInput();
            }
        }

        function onInputPromptChanged() {
            root.clearInput();
            root.submitting = false;
            root.focusInput();
        }

        function onSelectedIdentityChanged() {
            root.clearInput();
            root.showAuthError = false;
            root.submitting = false;
            root.focusInput();
        }

        function onAuthenticationFailed() {
            root.clearInput();
            root.submitting = false;
            root.showAuthError = true;
            root.focusInput();
        }

        function onFailedChanged() {
            if (root.flow && root.flow.failed) {
                root.clearInput();
                root.submitting = false;
                root.showAuthError = true;
                root.focusInput();
            }
        }
    }

    Item {
        id: dialogRoot
        anchors.fill: parent

        Keys.onEscapePressed: PolkitService.cancel()

        // Dimmed backdrop absorbs clicks without auto-cancelling on accidental misclick
        Rectangle {
            anchors.fill: parent
            color: "#80000000"

            MouseArea {
                anchors.fill: parent
            }
        }

        // Centered auth card
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: Math.min(400, Math.max(280, parent.width - 32))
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

                // Header with icon & title
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: Theme.radiusMd
                        color: Theme.accentBg
                        border.width: 1
                        border.color: Theme.accent

                        IconImage {
                            id: polkitIcon
                            anchors.centerIn: parent
                            implicitWidth: 24
                            implicitHeight: 24
                            source: root.iconUrl
                            visible: root.iconUrl.length > 0 && status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !polkitIcon.visible
                            text: "󰌾"
                            font.family: Theme.fontMono
                            font.pixelSize: 18
                            color: Theme.accent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: "Authentication Required"
                            font.family: Theme.fontSans
                            font.pixelSize: 14
                            font.bold: true
                            color: Theme.text
                        }

                        Text {
                            visible: root.flow && (root.flow.actionId || "").length > 0
                            Layout.fillWidth: true
                            text: root.flow ? (root.flow.actionId || "") : ""
                            elide: Text.ElideMiddle
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textDim
                        }
                    }
                }

                // Request message
                Text {
                    visible: root.flow && (root.flow.message || "").length > 0
                    Layout.fillWidth: true
                    text: root.flow ? (root.flow.message || "") : ""
                    wrapMode: Text.Wrap
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    color: Theme.textMuted
                }

                // Identity display / selector
                ColumnLayout {
                    visible: root.identityList.length > 0 || root.selectedName.length > 0
                    Layout.fillWidth: true
                    spacing: 6

                    RowLayout {
                        visible: root.identityList.length <= 1 && root.selectedName.length > 0
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "󰀄"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: Theme.accent
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.selectedName
                            elide: Text.ElideRight
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Theme.text
                        }
                    }

                    Flow {
                        visible: root.identityList.length > 1
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: root.identityList

                            delegate: ActionChip {
                                required property var modelData
                                text: modelData.displayName || "User"
                                fontSize: 11
                                padX: 12
                                chipHeight: 26
                                active: root.flow && root.flow.selectedIdentity === modelData
                                mutedText: !(root.flow && root.flow.selectedIdentity === modelData)
                                enabled: !root.submitting
                                onClicked: PolkitService.selectIdentity(modelData)
                            }
                        }
                    }
                }

                // Prompt / password input (when PAM expects input)
                Rectangle {
                    visible: root.responseRequired
                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: 8
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: responseInput.activeFocus ? Theme.accent : Theme.border

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.IBeamCursor
                        onClicked: responseInput.forceActiveFocus()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            text: root.responseVisible ? "󰌌" : "󰌾"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: Theme.textMuted
                        }

                        TextInput {
                            id: responseInput
                            Layout.fillWidth: true
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: 13
                            echoMode: root.responseVisible ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "•"
                            inputMethodHints: root.responseVisible
                                ? Qt.ImhNone
                                : (Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase)
                            clip: true
                            selectByMouse: true
                            focus: true
                            enabled: root.responseRequired && !root.submitting

                            onVisibleChanged: {
                                if (visible && enabled)
                                    root.focusInput();
                            }
                            onEnabledChanged: {
                                if (visible && enabled)
                                    root.focusInput();
                            }

                            Keys.onEscapePressed: PolkitService.cancel()
                            onAccepted: root.submitCurrent()

                            Text {
                                visible: responseInput.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.cleanPrompt
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: 13
                            }
                        }
                    }
                }

                // Non-input status row (e.g. verifying or waiting for hardware token / U2F)
                Rectangle {
                    visible: !root.responseRequired
                    Layout.fillWidth: true
                    implicitHeight: statusText.implicitHeight + 16
                    radius: Theme.radiusSm
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Text {
                        id: statusText
                        anchors.fill: parent
                        anchors.margins: 8
                        text: root.supplementaryMsg.length > 0
                            ? root.supplementaryMsg
                            : (root.showAuthError
                                ? "Authentication failed. Please try again."
                                : (root.submitting ? "Authenticating..." : "Waiting for authentication..."))
                        wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignHCenter
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: (root.supplementaryError || root.showAuthError) ? Theme.danger : Theme.textMuted
                    }
                }

                // Supplementary PAM message / authentication error banner (shown only alongside input)
                Text {
                    visible: root.responseRequired && (root.supplementaryMsg.length > 0 || root.showAuthError)
                    Layout.fillWidth: true
                    text: root.supplementaryMsg.length > 0
                        ? root.supplementaryMsg
                        : "Authentication failed. Please try again."
                    wrapMode: Text.Wrap
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: (root.supplementaryError || root.showAuthError) ? Theme.danger : Theme.textMuted
                }

                // Footer action buttons
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 8

                    Item { Layout.fillWidth: true }

                    ActionChip {
                        text: "Cancel"
                        fontSize: 12
                        padX: 16
                        chipHeight: 34
                        onClicked: PolkitService.cancel()
                    }

                    ActionChip {
                        text: root.submitting ? "Authenticating..." : "Authenticate"
                        variant: "primary"
                        fontSize: 12
                        padX: 18
                        chipHeight: 34
                        enabled: root.responseRequired && !root.submitting
                        onClicked: root.submitCurrent()
                    }
                }
            }
        }
    }
}

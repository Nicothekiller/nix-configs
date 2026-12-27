pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Polkit

Scope {
    id: root

    readonly property bool isRegistered: agent.isRegistered
    readonly property bool isActive: agent.isActive
    readonly property var flow: agent.flow

    PolkitAgent {
        id: agent

        onIsRegisteredChanged: {
            if (isRegistered)
                console.log("PolkitService: registered polkit agent on", path);
            else
                console.warn("PolkitService: polkit agent is not registered");
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: false
        onTriggered: {
            if (!agent.isRegistered)
                console.warn("PolkitService: failed to register polkit agent on", agent.path);
        }
    }

    function submit(response) {
        if (!agent.flow || !agent.flow.isResponseRequired)
            return;
        agent.flow.submit(response);
    }

    function cancel() {
        if (!agent.flow)
            return;
        agent.flow.cancelAuthenticationRequest();
    }

    function selectIdentity(identity) {
        if (!agent.flow || !identity)
            return;
        agent.flow.selectedIdentity = identity;
    }
}

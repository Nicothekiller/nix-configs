pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Bluetooth

Scope {
    id: root

    // Shared minute-precision clock (used by Bar & LockScreen)
    SystemClock {
        id: minuteClock
        precision: SystemClock.Minutes
    }
    readonly property alias clockDate: minuteClock.date

    // PipeWire default sink/source (single global tracker)
    PwObjectTracker {
        objects: {
            const list = [];
            if (Pipewire.defaultAudioSink)
                list.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource)
                list.push(Pipewire.defaultAudioSource);
            return list;
        }
    }

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property var audioSource: Pipewire.defaultAudioSource
    readonly property bool audioMuted: audioSink && audioSink.audio ? audioSink.audio.muted : false
    readonly property real audioVolume: audioSink && audioSink.audio ? audioSink.audio.volume : 0
    readonly property int audioPercent: Math.round(audioVolume * 100)

    function volumeGlyph(muted, pct) {
        if (muted || pct === 0)
            return "󰝟";
        if (pct < 35)
            return "󰕿";
        if (pct < 70)
            return "󰖀";
        return "󰕾";
    }

    // Battery state (UPower)
    readonly property var batDevice: UPower.displayDevice
    readonly property bool hasBattery: batDevice && batDevice.ready && batDevice.isLaptopBattery && batDevice.isPresent
    readonly property int batPercent: hasBattery ? Math.round(batDevice.percentage * 100) : 0
    readonly property bool batCharging: hasBattery && batDevice.state === UPowerDeviceState.Charging
    readonly property bool batFull: hasBattery && batDevice.state === UPowerDeviceState.FullyCharged
    readonly property bool batPlugged: hasBattery && !batCharging
        && (batDevice.state === UPowerDeviceState.PendingCharge || batFull || !UPower.onBattery)
    readonly property bool batPluggedNotCharging: hasBattery && !batCharging && !batFull
        && (batDevice.state === UPowerDeviceState.PendingCharge || !UPower.onBattery)

    // Bluetooth state
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property int btConnectedCount: {
        if (!btAdapter || !btAdapter.enabled || !btAdapter.devices)
            return 0;
        const devs = btAdapter.devices.values;
        let count = 0;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].connected)
                count++;
        }
        return count;
    }

    // Active MPRIS player (prefer playing player)
    readonly property var activePlayer: {
        const players = Mpris.players.values;
        if (players.length === 0)
            return null;
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing)
                return players[i];
        }
        return players[0] || null;
    }

    // Hyprland sorted positive-ID workspaces
    readonly property var sortedWorkspaces: {
        const raw = Hyprland.workspaces.values;
        const list = [];
        for (let i = 0; i < raw.length; i++) {
            const ws = raw[i];
            if (ws && ws.id > 0)
                list.push(ws);
        }
        list.sort((a, b) => a.id - b.id);
        return list;
    }
}

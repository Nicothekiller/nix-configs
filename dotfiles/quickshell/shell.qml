import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    // Wallpapers on every monitor (cycles every 30 minutes via WallpaperService)
    Variants {
        model: Quickshell.screens
        WallpaperLayer {}
    }

    // Top bar on every monitor
    Variants {
        model: Quickshell.screens
        Bar {}
    }

    // Identify badges on every monitor (only instantiated while identifying)
    LazyLoader {
        active: MonitorService.identifying
        Variants {
            model: Quickshell.screens
            MonitorIdentifyOverlay {}
        }
    }

    // Floating notification toasts & top OSD
    NotificationToasts {}
    OsdPopup {}

    // Lazy-loaded popups & overlays (zero surfaces / textures / timers while closed)
    LazyLoader { active: ShellState.activePopup === "launcher"; LauncherPopup {} }
    LazyLoader { active: ShellState.activePopup === "wallpaper"; WallpaperPopup {} }
    LazyLoader { active: ShellState.activePopup === "notifications"; NotificationDrawer {} }
    LazyLoader { active: ShellState.activePopup === "wifi"; WifiPopup {} }
    LazyLoader { active: ShellState.activePopup === "tailscale"; TailscalePopup {} }
    LazyLoader { active: ShellState.activePopup === "bluetooth"; BluetoothPopup {} }
    LazyLoader { active: ShellState.activePopup === "volume"; VolumePopup {} }
    LazyLoader { active: ShellState.activePopup === "battery"; BatteryPopup {} }
    LazyLoader { active: ShellState.activePopup === "clipboard"; ClipboardPopup {} }
    LazyLoader { active: ShellState.activePopup === "clock"; ClockPopup {} }
    LazyLoader { active: ShellState.activePopup === "media"; MediaPopup {} }
    LazyLoader { active: ShellState.activePopup === "tray"; TrayPopup {} }
    LazyLoader { active: ShellState.activePopup === "power"; PowerPopup {} }
    LazyLoader { active: ShellState.activePopup === "monitors"; MonitorPopup {} }

    LazyLoader { active: PolkitService.isActive && !ShellState.locked; PolkitDialog {} }

    LockScreen {}

    // IPC endpoints for Hyprland keybinds: `qs ipc call shell <fn>`
    IpcHandler {
        target: "shell"

        function toggleLauncher(): void {
            ShellState.toggle("launcher");
        }

        function toggleWallpaper(): void {
            ShellState.toggle("wallpaper");
        }

        function nextWallpaper(): void {
            WallpaperService.nextRandom();
        }

        function toggleNotifications(): void {
            ShellState.toggle("notifications");
            if (ShellState.activePopup === "notifications")
                NotificationService.markRead();
        }

        function toggleClipboard(): void {
            ShellState.toggle("clipboard");
            if (ShellState.activePopup === "clipboard")
                ClipboardService.refresh();
        }

        function togglePower(): void {
            ShellState.toggle("power");
        }

        function toggleMonitors(): void {
            ShellState.toggle("monitors");
        }

        function toggleTailscale(): void {
            ShellState.toggle("tailscale");
            if (ShellState.activePopup === "tailscale")
                TailscaleService.refresh();
        }

        function lock(): void {
            ShellState.lock();
        }

        function osdBrightness(): void {
            OsdService.showBrightness();
        }

        function osdCapsLock(): void {
            OsdService.showLockState("capslock");
        }

        function osdNumLock(): void {
            OsdService.showLockState("numlock");
        }

        function mediaPlayPause(): void {
            if (SystemState.activePlayer)
                SystemState.activePlayer.togglePlaying();
        }

        function mediaNext(): void {
            if (SystemState.activePlayer)
                SystemState.activePlayer.next();
        }

        function mediaPrev(): void {
            if (SystemState.activePlayer)
                SystemState.activePlayer.previous();
        }

        function closeAll(): void {
            ShellState.closeAll();
        }
    }
}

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

    // Identify badges on every monitor when triggered from MonitorPopup
    Variants {
        model: Quickshell.screens
        MonitorIdentifyOverlay {}
    }

    // Floating notification toasts & top OSD
    NotificationToasts {}
    OsdPopup {}

    // Popups & overlays
    LauncherPopup {}
    WallpaperPopup {}
    NotificationDrawer {}
    WifiPopup {}
    BluetoothPopup {}
    VolumePopup {}
    BatteryPopup {}
    ClipboardPopup {}
    ClockPopup {}
    MediaPopup {}
    TrayPopup {}
    PowerPopup {}
    MonitorPopup {}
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
            if (ShellState.activePopup === "notifications") {
                NotificationService.markRead();
            }
        }

        function toggleClipboard(): void {
            ShellState.toggle("clipboard");
            if (ShellState.activePopup === "clipboard") {
                ClipboardService.refresh();
            }
        }

        function togglePower(): void {
            ShellState.toggle("power");
        }

        function toggleMonitors(): void {
            ShellState.toggle("monitors");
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

        function closeAll(): void {
            ShellState.closeAll();
        }
    }
}

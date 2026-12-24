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

    // Floating notification toasts
    NotificationToasts {}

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

        function lock(): void {
            ShellState.lock();
        }

        function closeAll(): void {
            ShellState.closeAll();
        }
    }
}

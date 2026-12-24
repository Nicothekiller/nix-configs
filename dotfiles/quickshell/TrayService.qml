pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property var pinnedIds: []
    property var menuStack: [] // [{ title: string, handle: QsMenuHandle }]
    property bool openedDirectlyToMenu: false

    readonly property var currentMenu: menuStack.length > 0 ? menuStack[menuStack.length - 1] : null
    readonly property string statePath: Quickshell.env("HOME") + "/.cache/quickshell/pinned-tray.json"

    function itemKey(item) {
        if (!item)
            return "";
        return item.id || item.title || item.tooltipTitle || "";
    }

    function isPinned(item) {
        const key = itemKey(item);
        return key.length > 0 && pinnedIds.indexOf(key) !== -1;
    }

    function togglePin(item) {
        const key = itemKey(item);
        if (key.length === 0)
            return;
        if (pinnedIds.indexOf(key) !== -1) {
            pinnedIds = pinnedIds.filter(k => k !== key);
        } else {
            pinnedIds = pinnedIds.concat([key]);
        }
        savePinned();
    }

    function savePinned() {
        const payload = JSON.stringify(pinnedIds);
        Quickshell.execDetached([
            "sh",
            "-c",
            "mkdir -p \"$HOME/.cache/quickshell\" && printf '%s' \"$1\" > \"$2\"",
            "--",
            payload,
            statePath
        ]);
    }

    function openTrayList() {
        menuStack = [];
        openedDirectlyToMenu = false;
        ShellState.toggle("tray");
    }

    function openItemMenu(item, fromBar) {
        if (!item || !item.hasMenu || !item.menu)
            return;
        openedDirectlyToMenu = !!fromBar;
        menuStack = [{
            title: item.title || item.tooltipTitle || item.id || "Menu",
            handle: item.menu
        }];
        ShellState.open("tray");
    }

    function pushSubmenu(title, handle) {
        if (!handle)
            return;
        menuStack = menuStack.concat([{ title: title || "Submenu", handle: handle }]);
    }

    function popMenu() {
        if (menuStack.length > 1) {
            menuStack = menuStack.slice(0, menuStack.length - 1);
        } else if (openedDirectlyToMenu) {
            menuStack = [];
            ShellState.closeAll();
        } else {
            menuStack = [];
        }
    }

    function activateItem(item, forceMenu, fromBar) {
        if (!item)
            return;
        if (forceMenu || item.onlyMenu) {
            if (item.hasMenu && item.menu) {
                openItemMenu(item, fromBar);
            } else {
                item.activate();
                ShellState.closeAll();
            }
            return;
        }
        item.activate();
        if (!fromBar) {
            ShellState.closeAll();
        }
    }

    Connections {
        target: ShellState
        function onActivePopupChanged() {
            if (ShellState.activePopup !== "tray") {
                root.menuStack = [];
                root.openedDirectlyToMenu = false;
            }
        }
    }

    FileView {
        id: pinnedFile
        path: root.statePath
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (Array.isArray(parsed)) {
                    root.pinnedIds = parsed;
                }
            } catch (e) {
                root.pinnedIds = [];
            }
        }
    }
}

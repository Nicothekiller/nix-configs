pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property var pinnedIds: []
    property var menuStack: [] // [{ title: string, handle: QsMenuHandle, opener: QsMenuOpener }]
    property bool openedDirectlyToMenu: false

    readonly property var currentMenu: menuStack.length > 0 ? menuStack[menuStack.length - 1] : null
    readonly property string statePath: Quickshell.env("HOME") + "/.cache/quickshell/pinned-tray.json"

    Component {
        id: menuOpenerComponent
        QsMenuOpener {}
    }

    function clearMenus() {
        const oldStack = menuStack;
        menuStack = [];
        for (let i = oldStack.length - 1; i >= 0; i--) {
            if (oldStack[i] && oldStack[i].opener)
                oldStack[i].opener.destroy();
        }
    }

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
            "mkdir -p \"$HOME/.cache/quickshell\" && tmp=\"$2.tmp\" && printf '%s' \"$1\" > \"$tmp\" && mv \"$tmp\" \"$2\"",
            "--",
            payload,
            statePath
        ]);
    }

    function openTrayList() {
        clearMenus();
        openedDirectlyToMenu = false;
        ShellState.toggle("tray");
    }

    function openItemMenu(item, fromBar) {
        if (!item || !item.hasMenu || !item.menu)
            return;
        clearMenus();
        openedDirectlyToMenu = !!fromBar;
        const opener = menuOpenerComponent.createObject(root, { menu: item.menu });
        menuStack = [{
            title: item.title || item.tooltipTitle || item.id || "Menu",
            handle: item.menu,
            opener: opener
        }];
        ShellState.open("tray");
    }

    function pushSubmenu(title, handle) {
        if (!handle)
            return;
        const opener = menuOpenerComponent.createObject(root, { menu: handle });
        menuStack = menuStack.concat([{
            title: title || "Submenu",
            handle: handle,
            opener: opener
        }]);
    }

    function popMenu() {
        if (menuStack.length > 1) {
            const top = menuStack[menuStack.length - 1];
            menuStack = menuStack.slice(0, menuStack.length - 1);
            if (top && top.opener)
                top.opener.destroy();
        } else if (openedDirectlyToMenu) {
            clearMenus();
            ShellState.closeAll();
        } else {
            clearMenus();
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
                root.clearMenus();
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

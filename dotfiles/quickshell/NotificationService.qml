pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Scope {
    id: root

    readonly property alias historyModel: historyListModel
    readonly property alias popupModel: popupListModel
    readonly property int historyCount: historyListModel.count
    readonly property int popupCount: popupListModel.count

    property bool dnd: false
    property bool dndAllowCritical: true
    property int unreadCount: 0
    property bool hasReplyablePopup: false

    property var _entries: ({})
    property var _expireTimers: ({})
    property var _disposers: ({})

    readonly property string imageCacheDir: {
        const run = Quickshell.env("XDG_RUNTIME_DIR");
        const base = (run && run.length > 0) ? run : "/tmp";
        return base + "/quickshell-notif-images";
    }

    ListModel {
        id: historyListModel
    }

    ListModel {
        id: popupListModel
    }

    Component {
        id: entryComponent
        QtObject {
            property int notifId: 0
            property var notification: null
            property string appName: "Notification"
            property string summary: ""
            property string body: ""
            property int urgency: NotificationUrgency.Normal
            property string appIcon: ""
            property string image: ""
            property string cachedImage: ""
            property string desktopEntry: ""
            property bool isTransient: false
            property var hints: ({})
            property string timestamp: ""
            property bool unread: false
        }
    }

    Component {
        id: expireTimerComponent
        Timer {
            repeat: false
            running: false
        }
    }

    Component {
        id: cacheCopyProcComponent
        Process {
            property int targetNotifId: -1
            property string destPath: ""
            onExited: code => {
                const entry = root._entries[targetNotifId];
                if (code === 0 && entry) {
                    entry.cachedImage = "file://" + destPath;
                } else if (code === 0 && destPath.length > 0) {
                    Quickshell.execDetached(["rm", "-f", "--", destPath]);
                }
                destroy();
            }
        }
    }

    onDndChanged: {
        if (!dnd)
            return;
        for (let i = popupListModel.count - 1; i >= 0; i--) {
            const nid = popupListModel.get(i).notifId;
            const entry = _entries[nid];
            const urg = entryUrgency(entry);
            if (!(dndAllowCritical && urg === NotificationUrgency.Critical)) {
                expireHelper.cancel(nid);
                popupListModel.remove(i, 1);
                if (entry && entry.isTransient && entry.notification) {
                    entry.notification.expire();
                }
                _cleanupEntryIfUnused(nid);
            }
        }
        _syncReplyablePopup();
    }

    function entryById(notifId) {
        return _entries[notifId] || null;
    }

    function _findIndex(model, notifId) {
        for (let i = 0; i < model.count; i++) {
            if (model.get(i).notifId === notifId)
                return i;
        }
        return -1;
    }

    function _syncReplyablePopup() {
        for (let i = 0; i < popupListModel.count; i++) {
            const entry = _entries[popupListModel.get(i).notifId];
            if (entry && entry.notification && entry.notification.hasInlineReply) {
                hasReplyablePopup = true;
                return;
            }
        }
        hasReplyablePopup = false;
    }

    function _cleanupEntryIfUnused(notifId) {
        if (_findIndex(popupListModel, notifId) !== -1)
            return;
        if (_findIndex(historyListModel, notifId) !== -1)
            return;
        const dispose = _disposers[notifId];
        if (dispose) {
            delete _disposers[notifId];
            dispose();
        }
        const entry = _entries[notifId];
        if (!entry)
            return;
        if (entry.cachedImage && entry.cachedImage.length > 0) {
            const cachedPath = extractLocalPath(entry.cachedImage);
            if (cachedPath.length > 0)
                Quickshell.execDetached(["rm", "-f", "--", cachedPath]);
            entry.cachedImage = "";
        }
        delete _entries[notifId];
        Qt.callLater(() => entry.destroy());
    }

    function entryUrgency(entry) {
        if (!entry)
            return NotificationUrgency.Normal;
        return entry.notification ? entry.notification.urgency : entry.urgency;
    }

    function extractLocalPath(img) {
        if (!img || typeof img !== "string")
            return "";
        let s = img;
        if (s.startsWith("image://icon//")) {
            s = s.substring("image://icon/".length);
        } else if (s.startsWith("file://")) {
            s = s.substring("file://".length);
            const q = s.search(/[?#]/);
            if (q !== -1)
                s = s.substring(0, q);
            try {
                s = decodeURIComponent(s);
            } catch (e) {}
        }
        const q = s.search(/[?#]/);
        if (q !== -1)
            s = s.substring(0, q);
        if (!s.startsWith("/"))
            return "";
        return s;
    }

    function _isEphemeralImagePath(path) {
        if (!path || path.indexOf("/../") !== -1 || path.endsWith("/.."))
            return false;
        if (path.startsWith(imageCacheDir + "/"))
            return false;
        if (path.startsWith("/tmp/"))
            return true;
        const tmpdir = Quickshell.env("TMPDIR");
        if (tmpdir && tmpdir.length > 1) {
            const prefix = tmpdir.endsWith("/") ? tmpdir : (tmpdir + "/");
            if (path.startsWith(prefix))
                return true;
        }
        return false;
    }

    function _cacheTempImageIfNeeded(entry, rawImage) {
        if (!entry || entry.isTransient)
            return;
        const srcPath = extractLocalPath(rawImage);
        if (!_isEphemeralImagePath(srcPath))
            return;
        const dstPath = imageCacheDir + "/" + entry.notifId + ".png";
        const proc = cacheCopyProcComponent.createObject(root, {
            targetNotifId: entry.notifId,
            destPath: dstPath,
            command: ["sh", "-c", '[ -f "$1" ] && mkdir -p "$2" && cp -- "$1" "$3"', "_", srcPath, root.imageCacheDir, dstPath]
        });
        if (proc)
            proc.running = true;
    }

    function resolveImage(img) {
        if (!img || img.length === 0)
            return "";
        if (img.startsWith("image://icon//")) {
            const local = extractLocalPath(img);
            return local.length > 0 ? ("file://" + local) : "";
        }
        if (img.startsWith("file://") || img.startsWith("image://"))
            return img;
        if (img.startsWith("/"))
            return "file://" + img;
        return Quickshell.iconPath(img, true) || "";
    }

    function resolveIcon(appIcon, desktopEntry) {
        if (appIcon && appIcon.length > 0) {
            if (appIcon.startsWith("file://") || appIcon.startsWith("image://"))
                return appIcon;
            if (appIcon.startsWith("/"))
                return "file://" + appIcon;
            const iconPath = Quickshell.iconPath(appIcon, true);
            if (iconPath && iconPath.length > 0)
                return iconPath;
        }
        if (desktopEntry && desktopEntry.length > 0) {
            const entryPath = Quickshell.iconPath(desktopEntry, true);
            if (entryPath && entryPath.length > 0)
                return entryPath;
        }
        return "";
    }

    // Preserve safe freedesktop notification markup tags (b, i, u, br, and http(s)/mailto links)
    // and escape stray/unclosed '<' characters so Qt StyledText never drops plain text.
    function sanitizeBody(raw) {
        if (!raw || raw.length === 0)
            return "";
        const allowed = /^<\/?(?:b|i|u|br\s*\/?)>$|^<a\s+href=(?:"(?:https?:\/\/|mailto:)[^"]*"|'(?:https?:\/\/|mailto:)[^']*')\s*>$|^<\/a>$/i;
        const out = raw.replace(/<[^>]*>|<|&(?!(?:amp|lt|gt|quot|apos|#\d+|#x[0-9a-fA-F]+);)/g, token => {
            if (token === "&")
                return "&amp;";
            if (token === "<")
                return "&lt;";
            if (allowed.test(token))
                return token;
            return token.replace(/</g, "&lt;").replace(/>/g, "&gt;");
        });
        return out.replace(/\r?\n/g, "<br/>");
    }

    function openLink(link) {
        if (!link || typeof link !== "string")
            return;
        if (/^(?:https?:\/\/|mailto:)/i.test(link))
            Qt.openUrlExternally(link);
    }

    function visibleActions(actions) {
        if (!actions)
            return [];
        const out = [];
        for (let i = 0; i < actions.length; i++) {
            const act = actions[i];
            if (act && act.identifier !== "default")
                out.push(act);
        }
        return out;
    }

    function hasDefaultAction(actions) {
        if (!actions)
            return false;
        for (let i = 0; i < actions.length; i++) {
            if (actions[i] && actions[i].identifier === "default")
                return true;
        }
        return false;
    }

    function progressValue(hints) {
        if (!hints || typeof hints.value !== "number" || !isFinite(hints.value))
            return -1;
        return Math.max(0, Math.min(100, hints.value));
    }

    function computeTimeoutMs(notification) {
        if (!notification)
            return 5000;
        if (notification.urgency === NotificationUrgency.Critical)
            return 0;
        if (notification.expireTimeout === 0)
            return 0;
        if (notification.expireTimeout > 0)
            return Math.max(1500, Math.min(Math.round(notification.expireTimeout * 1000), 30000));
        return notification.urgency === NotificationUrgency.Low ? 3500 : 5000;
    }

    function _snapshotEntry(entry) {
        const n = entry ? entry.notification : null;
        if (!n)
            return;
        entry.appName = n.appName || entry.appName || "Notification";
        entry.summary = n.summary || "";
        entry.body = n.body || "";
        entry.urgency = n.urgency;
        entry.appIcon = n.appIcon || "";
        entry.image = n.image || "";
        entry.desktopEntry = n.desktopEntry || "";
        entry.hints = n.hints || ({});
    }

    function _ingestNotification(notification, isCarriedOver) {
        if (!notification || _entries[notification.id])
            return;

        const allowPopup = !isCarriedOver
            && (!root.dnd || (root.dndAllowCritical && notification.urgency === NotificationUrgency.Critical));

        // Do not leak undisplayed transient notifications in server.trackedNotifications.
        if (notification.transient && !allowPopup) {
            notification.tracked = false;
            return;
        }

        notification.tracked = true;

        const entry = entryComponent.createObject(root, {
            notifId: notification.id,
            notification: notification,
            appName: notification.appName || "Notification",
            summary: notification.summary || "",
            body: notification.body || "",
            urgency: notification.urgency,
            appIcon: notification.appIcon || "",
            image: notification.image || "",
            desktopEntry: notification.desktopEntry || "",
            isTransient: notification.transient,
            hints: notification.hints || ({}),
            timestamp: Qt.formatTime(new Date(), "HH:mm"),
            unread: false
        });
        if (!entry)
            return;

        _entries[entry.notifId] = entry;
        _cacheTempImageIfNeeded(entry, notification.image);

        if (!notification.transient) {
            const shouldMarkUnread = !isCarriedOver && ShellState.activePopup !== "notifications";
            entry.unread = shouldMarkUnread;
            if (shouldMarkUnread)
                root.unreadCount = root.unreadCount + 1;

            historyListModel.insert(0, { notifId: entry.notifId });
            while (historyListModel.count > 50) {
                const evictedId = historyListModel.get(historyListModel.count - 1).notifId;
                historyListModel.remove(historyListModel.count - 1, 1);
                const evicted = _entries[evictedId];
                if (evicted && evicted.unread && root.unreadCount > 0) {
                    evicted.unread = false;
                    root.unreadCount = root.unreadCount - 1;
                }
                if (evicted && evicted.notification && _findIndex(popupListModel, evictedId) === -1) {
                    evicted.notification.dismiss();
                }
                _cleanupEntryIfUnused(evictedId);
            }
        }

        if (allowPopup) {
            popupListModel.insert(0, { notifId: entry.notifId });
            while (popupListModel.count > 4) {
                const droppedId = popupListModel.get(popupListModel.count - 1).notifId;
                expireHelper.cancel(droppedId);
                popupListModel.remove(popupListModel.count - 1, 1);
                const dropped = _entries[droppedId];
                if (dropped && dropped.isTransient && dropped.notification) {
                    dropped.notification.expire();
                }
                _cleanupEntryIfUnused(droppedId);
            }
            _syncReplyablePopup();

            const timeoutMs = root.computeTimeoutMs(notification);
            if (timeoutMs > 0) {
                expireHelper.schedule(entry.notifId, timeoutMs);
            }
        }

        let disposed = false;

        const onReplyChanged = () => {
            if (disposed)
                return;
            root._syncReplyablePopup();
        };

        const onClosed = reason => {
            if (disposed)
                return;
            root._snapshotEntry(entry);
            entry.notification = null;
            root.removePopupById(entry.notifId);

            if (reason === NotificationCloseReason.CloseRequested) {
                if (entry.unread && root.unreadCount > 0) {
                    entry.unread = false;
                    root.unreadCount = root.unreadCount - 1;
                }
                const histIdx = root._findIndex(historyListModel, entry.notifId);
                if (histIdx !== -1)
                    historyListModel.remove(histIdx, 1);
                root._cleanupEntryIfUnused(entry.notifId);
            }
        };

        _disposers[entry.notifId] = () => {
            disposed = true;
            try {
                notification.hasInlineReplyChanged.disconnect(onReplyChanged);
                notification.closed.disconnect(onClosed);
            } catch (e) {}
        };

        notification.hasInlineReplyChanged.connect(onReplyChanged);
        notification.closed.connect(onClosed);
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: true

        onNotification: notification => {
            root._ingestNotification(notification, notification.lastGeneration);
        }
    }

    Component.onCompleted: {
        if (server.trackedNotifications && server.trackedNotifications.values) {
            const carried = server.trackedNotifications.values;
            for (let i = 0; i < carried.length; i++) {
                if (carried[i])
                    root._ingestNotification(carried[i], true);
            }
        }
    }

    QtObject {
        id: expireHelper

        function cancel(notifId) {
            const existing = root._expireTimers[notifId];
            if (existing) {
                if (existing.timer) {
                    existing.timer.stop();
                    existing.timer.destroy();
                }
                delete root._expireTimers[notifId];
            }
        }

        function clearAll() {
            const keys = Object.keys(root._expireTimers);
            for (let i = 0; i < keys.length; i++) {
                const state = root._expireTimers[keys[i]];
                if (state && state.timer) {
                    state.timer.stop();
                    state.timer.destroy();
                }
            }
            root._expireTimers = {};
        }

        function schedule(notifId, ms) {
            cancel(notifId);
            const t = expireTimerComponent.createObject(root, {
                interval: ms
            });
            if (!t)
                return;
            root._expireTimers[notifId] = {
                timer: t,
                remainingMs: ms,
                startedAt: Date.now(),
                pauseReasons: ({})
            };
            t.triggered.connect(() => {
                delete root._expireTimers[notifId];
                const entry = root._entries[notifId];
                const transientNotif = (entry && entry.isTransient) ? entry.notification : null;
                root.removePopupById(notifId);
                if (transientNotif) {
                    transientNotif.expire();
                }
                t.destroy();
            });
            t.start();
        }

        function pause(notifId, reason) {
            const state = root._expireTimers[notifId];
            if (!state || !state.timer)
                return;
            const key = reason || "default";
            const wasPaused = Object.keys(state.pauseReasons).length > 0;
            state.pauseReasons[key] = true;
            if (!wasPaused) {
                const elapsed = Date.now() - state.startedAt;
                state.remainingMs = Math.max(800, state.remainingMs - elapsed);
                state.timer.stop();
            }
        }

        function resume(notifId, reason) {
            const state = root._expireTimers[notifId];
            if (!state || !state.timer)
                return;
            const key = reason || "default";
            if (!state.pauseReasons[key])
                return;
            delete state.pauseReasons[key];
            if (Object.keys(state.pauseReasons).length === 0) {
                state.timer.interval = state.remainingMs;
                state.startedAt = Date.now();
                state.timer.start();
            }
        }
    }

    function pauseTimer(notifId, reason) {
        expireHelper.pause(notifId, reason);
    }

    function resumeTimer(notifId, reason) {
        expireHelper.resume(notifId, reason);
    }

    function removePopupById(notifId) {
        expireHelper.cancel(notifId);
        const idx = _findIndex(popupListModel, notifId);
        if (idx !== -1)
            popupListModel.remove(idx, 1);
        _syncReplyablePopup();
        _cleanupEntryIfUnused(notifId);
    }

    function dismissPopup(entry) {
        if (!entry)
            return;
        const notifId = entry.notifId;
        const transientNotif = entry.isTransient ? entry.notification : null;
        removePopupById(notifId);
        if (transientNotif) {
            transientNotif.dismiss();
        }
    }

    function _removeAndDismissEntry(entry) {
        if (!entry)
            return;
        const notifId = entry.notifId;
        const liveNotif = entry.notification;
        if (entry.unread && unreadCount > 0) {
            entry.unread = false;
            unreadCount = unreadCount - 1;
        }
        const histIdx = _findIndex(historyListModel, notifId);
        if (histIdx !== -1)
            historyListModel.remove(histIdx, 1);
        removePopupById(notifId);
        _cleanupEntryIfUnused(notifId);
        if (liveNotif) {
            liveNotif.dismiss();
        }
    }

    function dismissHistory(entry) {
        _removeAndDismissEntry(entry);
    }

    function invokeAction(entry, action) {
        if (!entry || !action)
            return;
        const resident = entry.notification ? entry.notification.resident : false;
        action.invoke();
        if (!resident) {
            _removeAndDismissEntry(entry);
        }
    }

    function invokeDefaultAction(entry) {
        const notif = entry ? entry.notification : null;
        if (!notif || !notif.actions)
            return false;
        for (let i = 0; i < notif.actions.length; i++) {
            const act = notif.actions[i];
            if (act && act.identifier === "default") {
                invokeAction(entry, act);
                return true;
            }
        }
        return false;
    }

    function sendReply(entry, text) {
        const trimmed = (text || "").trim();
        if (!trimmed || !entry || !entry.notification)
            return;
        const resident = entry.notification.resident;
        entry.notification.sendInlineReply(trimmed);
        if (!resident) {
            _removeAndDismissEntry(entry);
        }
    }

    function clearAll() {
        expireHelper.clearAll();
        const disposerKeys = Object.keys(_disposers);
        for (let i = 0; i < disposerKeys.length; i++) {
            const dispose = _disposers[disposerKeys[i]];
            if (dispose)
                dispose();
        }
        _disposers = {};

        const keys = Object.keys(_entries);
        const toDismiss = [];
        const toDestroy = [];
        const toRemoveFiles = [];
        for (let i = 0; i < keys.length; i++) {
            const entry = _entries[keys[i]];
            if (!entry)
                continue;
            if (entry.cachedImage && entry.cachedImage.length > 0) {
                const cachedPath = extractLocalPath(entry.cachedImage);
                if (cachedPath.length > 0)
                    toRemoveFiles.push(cachedPath);
                entry.cachedImage = "";
            }
            if (entry.notification)
                toDismiss.push(entry.notification);
            toDestroy.push(entry);
        }
        historyListModel.clear();
        popupListModel.clear();
        _entries = {};
        unreadCount = 0;
        hasReplyablePopup = false;

        for (let i = 0; i < toDismiss.length; i++) {
            toDismiss[i].dismiss();
        }
        if (toRemoveFiles.length > 0) {
            Quickshell.execDetached(["rm", "-f", "--"].concat(toRemoveFiles));
        }
        Qt.callLater(() => {
            for (let i = 0; i < toDestroy.length; i++) {
                toDestroy[i].destroy();
            }
        });
    }

    function markRead() {
        const keys = Object.keys(_entries);
        for (let i = 0; i < keys.length; i++) {
            if (_entries[keys[i]])
                _entries[keys[i]].unread = false;
        }
        unreadCount = 0;
    }
}

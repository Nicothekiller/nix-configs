pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Scope {
    id: root

    property var history: []
    property var popups: []
    property bool dnd: false
    property int unreadCount: 0

    NotificationServer {
        id: server
        keepOnReload: false
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: notification => {
            notification.tracked = true;

            const entry = {
                id: notification.id,
                notification: notification,
                appName: notification.appName || "Notification",
                summary: notification.summary || "",
                body: notification.body || "",
                urgency: notification.urgency,
                timestamp: Qt.formatTime(new Date(), "HH:mm")
            };

            root.history = [entry].concat(root.history).slice(0, 50);

            if (ShellState.activePopup !== "notifications") {
                root.unreadCount = root.unreadCount + 1;
            }

            if (!root.dnd) {
                root.popups = [entry].concat(root.popups).slice(0, 4);
                const timeoutMs = (notification.expireTimeout > 0) ? notification.expireTimeout : 5000;
                expireHelper.schedule(entry.id, timeoutMs);
            }

            notification.closed.connect(() => {
                root.removePopupById(entry.id);
            });
        }
    }

    QtObject {
        id: expireHelper

        function schedule(notifId, ms) {
            const t = Qt.createQmlObject(
                'import QtQuick; Timer { repeat: false; running: false }',
                root
            );
            t.interval = Math.max(1500, Math.min(ms, 15000));
            t.triggered.connect(() => {
                root.removePopupById(notifId);
                t.destroy();
            });
            t.start();
        }
    }

    function removePopupById(notifId) {
        popups = popups.filter(item => item.id !== notifId);
    }

    function dismissPopup(entry) {
        removePopupById(entry.id);
    }

    function dismissHistory(entry) {
        if (entry.notification) {
            entry.notification.dismiss();
        }
        history = history.filter(item => item.id !== entry.id);
        removePopupById(entry.id);
    }

    function clearAll() {
        for (let i = 0; i < history.length; i++) {
            if (history[i].notification) {
                history[i].notification.dismiss();
            }
        }
        history = [];
        popups = [];
        unreadCount = 0;
    }

    function markRead() {
        unreadCount = 0;
    }
}

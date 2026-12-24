pragma Singleton
import QtQuick

QtObject {
    property string activePopup: ""
    property bool locked: false

    function toggle(name) {
        activePopup = (activePopup === name) ? "" : name;
    }

    function open(name) {
        activePopup = name;
    }

    function closeAll() {
        activePopup = "";
    }

    function lock() {
        closeAll();
        locked = true;
    }
}

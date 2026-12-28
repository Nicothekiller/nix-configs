import QtQuick
import QtQuick.Layouts

ShellPopup {
    id: root

    placement: "top-modal"
    cardPadding: 14
    dimBackdrop: true
    exclusiveFocus: true
    handleEscape: false

    property string query: ""
    property int selectedIndex: 0
    property bool keyboardNav: true
    property real lastPointerX: -1
    property real lastPointerY: -1

    property string searchIcon: "󰍉"
    property color searchIconColor: Theme.textMuted
    property string placeholder: "Search..."
    property bool handleShiftDelete: false
    property var items: []
    property Component itemDelegate: null
    property Component emptyDelegate: null
    property alias searchTrailing: searchTrailingHost.data
    property alias footer: footerHost.data
    readonly property alias listView: resultsList

    signal accepted(var item, int index)
    signal shiftDeletePressed(var item, int index)

    onItemsChanged: {
        if (!items || items.length === 0) {
            selectedIndex = 0;
        } else if (selectedIndex >= items.length) {
            selectedIndex = items.length - 1;
        }
    }

    Component.onCompleted: searchInput.forceActiveFocus()

    function acceptSelected() {
        if (items && items.length > 0 && selectedIndex >= 0 && selectedIndex < items.length) {
            accepted(items[selectedIndex], selectedIndex);
        }
    }

    function trackPointerHover(sourceItem, mouseX, mouseY, index) {
        const pt = sourceItem.mapToItem(root.card, mouseX, mouseY);
        if (lastPointerX < 0) {
            lastPointerX = pt.x;
            lastPointerY = pt.y;
            return;
        }
        if (Math.abs(pt.x - lastPointerX) > 2 || Math.abs(pt.y - lastPointerY) > 2) {
            lastPointerX = pt.x;
            lastPointerY = pt.y;
            keyboardNav = false;
            selectedIndex = index;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Search bar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: Theme.radiusMd
            color: Theme.surfaceAlt
            border.width: 1
            border.color: searchInput.activeFocus ? Theme.accent : Theme.border

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: root.searchIcon
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                    color: root.searchIconColor
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    color: Theme.text
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    clip: true
                    selectByMouse: true

                    onTextChanged: {
                        root.query = text;
                        root.selectedIndex = 0;
                        root.keyboardNav = true;
                    }

                    Keys.onEscapePressed: ShellState.closeAll()
                    Keys.onReturnPressed: root.acceptSelected()
                    Keys.onEnterPressed: root.acceptSelected()
                    Keys.onDeletePressed: event => {
                        if (root.handleShiftDelete && (event.modifiers & Qt.ShiftModifier)) {
                            if (root.items && root.items.length > 0
                                    && root.selectedIndex >= 0
                                    && root.selectedIndex < root.items.length) {
                                root.shiftDeletePressed(root.items[root.selectedIndex], root.selectedIndex);
                            }
                            event.accepted = true;
                        }
                    }
                    Keys.onDownPressed: {
                        if (root.items && root.items.length > 0) {
                            root.keyboardNav = true;
                            root.selectedIndex = Math.min(root.items.length - 1, root.selectedIndex + 1);
                            resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                        }
                    }
                    Keys.onUpPressed: {
                        if (root.items && root.items.length > 0) {
                            root.keyboardNav = true;
                            root.selectedIndex = Math.max(0, root.selectedIndex - 1);
                            resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                        }
                    }

                    Text {
                        visible: searchInput.text.length === 0
                        text: root.placeholder
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                RowLayout {
                    id: searchTrailingHost
                    visible: children.length > 0
                    spacing: 8
                }
            }
        }

        // Optional empty state
        Loader {
            visible: root.emptyDelegate !== null && (!root.items || root.items.length === 0)
            active: visible
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: root.emptyDelegate
        }

        // Results list
        ListView {
            id: resultsList
            visible: root.emptyDelegate === null || (root.items && root.items.length > 0)
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: root.items
            delegate: root.itemDelegate
        }

        // Optional footer slot
        RowLayout {
            id: footerHost
            visible: children.length > 0
            Layout.fillWidth: true
            spacing: 12
        }
    }
}

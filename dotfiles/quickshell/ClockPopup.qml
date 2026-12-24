import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    visible: ShellState.activePopup === "clock"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-popup"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    property int displayYear: new Date().getFullYear()
    property int displayMonth: new Date().getMonth() // 0-11

    onVisibleChanged: {
        if (visible) {
            const now = new Date();
            displayYear = now.getFullYear();
            displayMonth = now.getMonth();
        }
    }

    function prevMonth() {
        if (displayMonth === 0) {
            displayMonth = 11;
            displayYear -= 1;
        } else {
            displayMonth -= 1;
        }
    }

    function nextMonth() {
        if (displayMonth === 11) {
            displayMonth = 0;
            displayYear += 1;
        } else {
            displayMonth += 1;
        }
    }

    function goToday() {
        const now = new Date();
        displayYear = now.getFullYear();
        displayMonth = now.getMonth();
    }

    readonly property bool isCurrentMonth: {
        const now = clock.date;
        return now.getFullYear() === displayYear && now.getMonth() === displayMonth;
    }

    readonly property string monthLabel: {
        const d = new Date(displayYear, displayMonth, 1);
        return Qt.formatDateTime(d, "MMMM yyyy");
    }

    readonly property var calendarDays: {
        const firstDay = new Date(displayYear, displayMonth, 1);
        // Convert JS getDay() (0=Sun..6=Sat) to Monday-first (0=Mon..6=Sun)
        const startOffset = (firstDay.getDay() + 6) % 7;
        const daysInMonth = new Date(displayYear, displayMonth + 1, 0).getDate();
        const prevMonthDays = new Date(displayYear, displayMonth, 0).getDate();

        const today = clock.date;
        const todayY = today.getFullYear();
        const todayM = today.getMonth();
        const todayD = today.getDate();

        const cells = [];
        for (let i = 0; i < 42; i++) {
            let dayNum;
            let inMonth = false;
            let isToday = false;

            if (i < startOffset) {
                dayNum = prevMonthDays - startOffset + i + 1;
            } else if (i < startOffset + daysInMonth) {
                dayNum = i - startOffset + 1;
                inMonth = true;
                isToday = (displayYear === todayY && displayMonth === todayM && dayNum === todayD);
            } else {
                dayNum = i - (startOffset + daysInMonth) + 1;
            }

            cells.push({
                day: dayNum,
                inMonth: inMonth,
                isToday: isToday
            });
        }
        return cells;
    }

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: ShellState.closeAll()

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Rectangle {
            width: 300
            implicitHeight: clockCol.implicitHeight + 28
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Theme.barHeight + 8
            radius: Theme.radiusLg
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: clockCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 12

                // Time & date header
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "HH:mm:ss")
                        font.family: Theme.fontMono
                        font.pixelSize: 28
                        font.weight: Font.Light
                        color: Theme.text
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "dddd, MMMM d, yyyy")
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        color: Theme.textMuted
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.borderSubtle
                }

                // Month navigation
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: Theme.radiusSm
                        color: prevArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt

                        Text {
                            anchors.centerIn: parent
                            text: "󰅁"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: Theme.text
                        }

                        MouseArea {
                            id: prevArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.prevMonth()
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: root.monthLabel
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.text
                    }

                    Rectangle {
                        visible: !root.isCurrentMonth
                        implicitWidth: todayLabel.implicitWidth + 10
                        implicitHeight: 24
                        radius: Theme.radiusSm
                        color: todayArea.containsMouse ? Theme.accentBg : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: todayLabel
                            anchors.centerIn: parent
                            text: "Today"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.accent
                        }

                        MouseArea {
                            id: todayArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.goToday()
                        }
                    }

                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: Theme.radiusSm
                        color: nextArea.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt

                        Text {
                            anchors.centerIn: parent
                            text: "󰅂"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: Theme.text
                        }

                        MouseArea {
                            id: nextArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.nextMonth()
                        }
                    }
                }

                // Weekday headers
                GridLayout {
                    Layout.fillWidth: true
                    columns: 7
                    rowSpacing: 4
                    columnSpacing: 4

                    Repeater {
                        model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

                        delegate: Text {
                            required property string modelData
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.textDim
                        }
                    }

                    // Calendar day cells
                    Repeater {
                        model: root.calendarDays

                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: Theme.radiusSm
                            color: modelData.isToday ? Theme.accent : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: modelData.day
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: modelData.isToday
                                color: modelData.isToday
                                    ? Theme.accentText
                                    : (modelData.inMonth ? Theme.text : Theme.textDim)
                                opacity: modelData.inMonth || modelData.isToday ? 1.0 : 0.45
                            }
                        }
                    }
                }
            }
        }
    }
}

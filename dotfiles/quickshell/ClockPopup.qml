import QtQuick
import QtQuick.Layouts
import Quickshell

ShellPopup {
    id: root

    popupId: "clock"
    placement: "top-center"
    cardWidth: 300
    cardPadding: 14

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    property int displayYear: new Date().getFullYear()
    property int displayMonth: new Date().getMonth()

    // Keyed by calendar day so the 42-cell grid only rebuilds at midnight, not every second.
    readonly property string todayKey: Qt.formatDate(clock.date, "yyyy-MM-dd")

    function goToday() {
        const now = new Date();
        displayYear = now.getFullYear();
        displayMonth = now.getMonth();
    }

    function stepMonth(delta) {
        let m = displayMonth + delta;
        let y = displayYear;
        if (m < 0) {
            m = 11;
            y -= 1;
        } else if (m > 11) {
            m = 0;
            y += 1;
        }
        displayYear = y;
        displayMonth = m;
    }

    Component.onCompleted: goToday()

    readonly property bool isCurrentMonth: {
        const parts = todayKey.split("-");
        return parseInt(parts[0], 10) === displayYear && (parseInt(parts[1], 10) - 1) === displayMonth;
    }

    readonly property string monthLabel: Qt.formatDateTime(new Date(displayYear, displayMonth, 1), "MMMM yyyy")

    readonly property var calendarDays: {
        const parts = todayKey.split("-");
        const todayY = parseInt(parts[0], 10);
        const todayM = parseInt(parts[1], 10) - 1;
        const todayD = parseInt(parts[2], 10);

        const firstDay = new Date(displayYear, displayMonth, 1);
        const startOffset = (firstDay.getDay() + 6) % 7;
        const daysInMonth = new Date(displayYear, displayMonth + 1, 0).getDate();
        const prevMonthDays = new Date(displayYear, displayMonth, 0).getDate();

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
            cells.push({ day: dayNum, inMonth: inMonth, isToday: isToday });
        }
        return cells;
    }

    ColumnLayout {
        width: parent.width
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: Qt.formatDateTime(clock.date, "HH:mm:ss")
                font.family: Theme.fontSans
                font.pixelSize: 28
                font.weight: Font.Light
                color: Theme.text
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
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

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ActionChip {
                text: "󰅁"
                mono: true
                fontSize: 14
                chipHeight: 26
                implicitWidth: 26
                onClicked: root.stepMonth(-1)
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

            ActionChip {
                visible: !root.isCurrentMonth
                text: "Today"
                fontSize: 10
                padX: 10
                chipHeight: 24
                active: true
                onClicked: root.goToday()
            }

            ActionChip {
                text: "󰅂"
                mono: true
                fontSize: 14
                chipHeight: 26
                implicitWidth: 26
                onClicked: root.stepMonth(1)
            }
        }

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
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.textDim
                }
            }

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
                        font.family: Theme.fontSans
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

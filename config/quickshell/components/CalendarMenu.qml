import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: calMenu
    readonly property bool isOpen: ShellState.activeMenu === "calendar"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.35)

    WlrLayershell.namespace: "quickshell:calendar"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property int displayYear: new Date().getFullYear()
    property int displayMonth: new Date().getMonth() // 0-11

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var dayHeaders: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

    readonly property var calendarCells: {
        const now = new Date()
        const todayY = now.getFullYear()
        const todayM = now.getMonth()
        const todayD = now.getDate()

        const firstDay = new Date(displayYear, displayMonth, 1).getDay()
        const daysInMonth = new Date(displayYear, displayMonth + 1, 0).getDate()
        const daysInPrev = new Date(displayYear, displayMonth, 0).getDate()

        let cells = []
        // Leading days from previous month
        for (let i = firstDay - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, inMonth: false, isToday: false })
        }
        // Current month days
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({
                day: d,
                inMonth: true,
                isToday: (displayYear === todayY && displayMonth === todayM && d === todayD)
            })
        }
        // Trailing days for 6 full rows (42 cells)
        let nextDay = 1
        while (cells.length < 42) {
            cells.push({ day: nextDay++, inMonth: false, isToday: false })
        }
        return cells
    }

    function goToday() {
        const now = new Date()
        displayYear = now.getFullYear()
        displayMonth = now.getMonth()
    }

    function prevMonth() {
        if (displayMonth === 0) {
            displayMonth = 11
            displayYear -= 1
        } else {
            displayMonth -= 1
        }
    }

    function nextMonth() {
        if (displayMonth === 11) {
            displayMonth = 0
            displayYear += 1
        } else {
            displayMonth += 1
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            goToday()
            calKeyTrap.forceActiveFocus()
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 310
        implicitHeight: calCol.implicitHeight + 28
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: 44
        }
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        Item {
            id: calKeyTrap
            focus: calMenu.isOpen
            Keys.onEscapePressed: ShellState.close()
            Keys.onLeftPressed: calMenu.prevMonth()
            Keys.onRightPressed: calMenu.nextMonth()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_T) {
                    calMenu.goToday()
                    event.accepted = true
                }
            }
        }

        ColumnLayout {
            id: calCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 14
            }
            spacing: 10

            // Month navigation header
            RowLayout {
                Layout.fillWidth: true

                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: prevMouse.containsMouse ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "‹"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }

                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calMenu.prevMonth()
                    }
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 26

                    Text {
                        anchors.centerIn: parent
                        text: calMenu.monthNames[calMenu.displayMonth] + " " + calMenu.displayYear
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calMenu.goToday()
                    }
                }

                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: nextMouse.containsMouse ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "›"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }

                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calMenu.nextMonth()
                    }
                }
            }

            // Day of week headers
            GridLayout {
                Layout.fillWidth: true
                columns: 7
                rowSpacing: 4
                columnSpacing: 4

                Repeater {
                    model: calMenu.dayHeaders
                    Text {
                        required property string modelData
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }

            // Days grid (6x7)
            GridLayout {
                Layout.fillWidth: true
                columns: 7
                rowSpacing: 4
                columnSpacing: 4

                Repeater {
                    model: calMenu.calendarCells

                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 30
                        radius: Theme.radiusSmall
                        color: modelData.isToday ? Theme.accent : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.day
                            color: modelData.isToday
                                ? Theme.accentFg
                                : (modelData.inMonth ? Theme.fg : Theme.fgMuted)
                            opacity: modelData.inMonth || modelData.isToday ? 1.0 : 0.45
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: modelData.isToday
                        }
                    }
                }
            }

            // Footer hint
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "←→ Month   T Today"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Esc Close"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }
        }
    }
}

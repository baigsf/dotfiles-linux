import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.I3
import Quickshell.Io
import Quickshell.Bluetooth
import ".."

PanelWindow {
    id: bar

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 34
    color: Theme.bg

    // Live system status state
    property string wifiSsid: ""
    property bool wifiConnected: false
    property string volumeText: "100%"
    property bool volumeMuted: false
    property string batteryText: ""
    property bool hasBattery: false

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Poll Wi-Fi, Volume, and Battery cleanly every 4 seconds
    Process {
        id: statusPoll
        command: [
            "sh", "-c",
            "wifi=$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}'); " +
            "vol=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true); " +
            "bat=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1 || true); " +
            "printf 'WIFI=%s\\nVOL=%s\\nBAT=%s\\n' \"$wifi\" \"$vol\" \"$bat\""
        ]
        running: true

        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("WIFI=")) {
                    const s = line.slice(5).trim()
                    bar.wifiConnected = s.length > 0
                    bar.wifiSsid = s
                } else if (line.startsWith("VOL=")) {
                    const v = line.slice(4).trim()
                    bar.volumeMuted = v.indexOf("MUTED") !== -1
                    const m = v.match(/([0-9]+\.[0-9]+)/)
                    if (m) {
                        bar.volumeText = Math.round(parseFloat(m[1]) * 100) + "%"
                    }
                } else if (line.startsWith("BAT=")) {
                    const b = line.slice(4).trim()
                    bar.hasBattery = b.length > 0
                    bar.batteryText = b.length > 0 ? (b + "%") : ""
                }
            }
        }
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        onTriggered: statusPoll.running = true
    }

    Process {
        id: muteToggleProc
        command: ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
        onExited: statusPoll.running = true
    }

    Process {
        id: volUpProc
        command: ["wpctl", "set-volume", "-l", "1.5", "@DEFAULT_AUDIO_SINK@", "5%+"]
        onExited: statusPoll.running = true
    }

    Process {
        id: volDownProc
        command: ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "5%-"]
        onExited: statusPoll.running = true
    }

    // Bottom hairline border
    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 1
        color: Theme.border
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 8

        // Left: Omarchy Menu button + Sway Workspaces
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            // Omarchy Menu trigger
            Rectangle {
                implicitWidth: 26
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "omarchy" ? Theme.accent : (omarchyMouse.containsMouse ? Theme.surface : "transparent")
                border.width: 1
                border.color: ShellState.activeMenu === "omarchy" ? Theme.accent : Theme.border

                Text {
                    anchors.centerIn: parent
                    text: "◈"
                    color: ShellState.activeMenu === "omarchy" ? Theme.accentFg : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }

                MouseArea {
                    id: omarchyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("omarchy")
                }
            }

            // Sway Workspaces (via Sway's i3-compatible IPC)
            Repeater {
                model: I3.workspaces

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool focused: modelData.focused
                    readonly property bool urgent: modelData.urgent

                    implicitWidth: Math.max(24, wsText.implicitWidth + 12)
                    implicitHeight: 22
                    radius: Theme.radiusSmall
                    color: focused ? Theme.accent : (urgent ? Theme.red : (wsMouse.containsMouse ? Theme.surface : Theme.bgAlt))
                    border.width: 1
                    border.color: focused ? Theme.accent : Theme.border

                    Text {
                        id: wsText
                        anchors.centerIn: parent
                        text: modelData.name
                        color: focused ? Theme.accentFg : Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: focused
                    }

                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: I3.dispatch("workspace " + modelData.name)
                    }
                }
            }
        }

        // Spacer
        Item { Layout.fillWidth: true }

        // Right: Theme, Wi-Fi, Bluetooth, Volume, Battery, Notifications, Power
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            // Theme Pill
            Rectangle {
                implicitWidth: themeRow.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "theme" ? Theme.accent : (themeMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                border.width: 1
                border.color: ShellState.activeMenu === "theme" ? Theme.accent : Theme.border

                Row {
                    id: themeRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        text: "◐"
                        color: ShellState.activeMenu === "theme" ? Theme.accentFg : Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                    Text {
                        text: Theme.name
                        color: ShellState.activeMenu === "theme" ? Theme.accentFg : Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: themeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("theme")
                }
            }

            // Wi-Fi Pill
            Rectangle {
                implicitWidth: wifiText.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "wifi" ? Theme.accent : (wifiMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                border.width: 1
                border.color: ShellState.activeMenu === "wifi" ? Theme.accent : Theme.border

                Text {
                    id: wifiText
                    anchors.centerIn: parent
                    text: bar.wifiConnected ? ("WiFi " + bar.wifiSsid) : "WiFi Off"
                    color: ShellState.activeMenu === "wifi" ? Theme.accentFg : (bar.wifiConnected ? Theme.fg : Theme.fgMuted)
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: wifiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("wifi")
                }
            }

            // Bluetooth Pill
            Rectangle {
                readonly property bool btEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                implicitWidth: btText.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "bluetooth" ? Theme.accent : (btMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                border.width: 1
                border.color: ShellState.activeMenu === "bluetooth" ? Theme.accent : Theme.border

                Text {
                    id: btText
                    anchors.centerIn: parent
                    text: parent.btEnabled ? "BT On" : "BT Off"
                    color: ShellState.activeMenu === "bluetooth" ? Theme.accentFg : (parent.btEnabled ? Theme.fg : Theme.fgMuted)
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: btMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("bluetooth")
                }
            }

            // Volume Pill
            Rectangle {
                implicitWidth: volText.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "volume" ? Theme.accent : (volMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                border.width: 1
                border.color: ShellState.activeMenu === "volume" ? Theme.accent : Theme.border

                Text {
                    id: volText
                    anchors.centerIn: parent
                    text: bar.volumeMuted ? "Mute" : ("Vol " + bar.volumeText)
                    color: ShellState.activeMenu === "volume" ? Theme.accentFg : (bar.volumeMuted ? Theme.fgMuted : Theme.fg)
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: volMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            muteToggleProc.running = true
                        } else {
                            ShellState.toggle("volume")
                        }
                    }
                    onWheel: wheel => {
                        if (wheel.angleDelta.y > 0) {
                            volUpProc.running = true
                        } else if (wheel.angleDelta.y < 0) {
                            volDownProc.running = true
                        }
                    }
                }
            }

            // Battery Pill (only visible if a battery exists)
            Rectangle {
                visible: bar.hasBattery
                implicitWidth: batText.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: Theme.bgAlt
                border.width: 1
                border.color: Theme.border

                Text {
                    id: batText
                    anchors.centerIn: parent
                    text: "Bat " + bar.batteryText
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            // Notifications Bell Pill
            Rectangle {
                implicitWidth: notifText.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "notifications" ? Theme.accent : (notifMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                border.width: 1
                border.color: ShellState.activeMenu === "notifications" ? Theme.accent : Theme.border

                Text {
                    id: notifText
                    anchors.centerIn: parent
                    text: ShellState.dnd ? "DND" : ("Notif" + (ShellState.notificationCount > 0 ? (" " + ShellState.notificationCount) : ""))
                    color: ShellState.activeMenu === "notifications" ? Theme.accentFg : (ShellState.dnd ? Theme.fgMuted : Theme.fg)
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: notifMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("notifications")
                }
            }

            // Power Button
            Rectangle {
                implicitWidth: 26
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "power" ? Theme.accent : (powerMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                border.width: 1
                border.color: ShellState.activeMenu === "power" ? Theme.accent : Theme.border

                Text {
                    anchors.centerIn: parent
                    text: "⏻"
                    color: ShellState.activeMenu === "power" ? Theme.accentFg : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                MouseArea {
                    id: powerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("power")
                }
            }
        }
    }

    // True center clock (independent of left/right pill widths)
    Text {
        anchors.centerIn: parent
        text: Qt.formatDateTime(clock.date, "ddd MMM d  HH:mm")
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 12
        font.bold: true
    }
}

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
    property string tailscaleState: "Stopped"
    readonly property bool tailscaleConnected: tailscaleState === "Running"
    readonly property bool tailscaleNeedsLogin: tailscaleState === "NeedsLogin"
    property var pendingTsCmd: []
    property int volumePercent: 100
    property bool volumeMuted: false
    property string batteryText: ""
    property bool hasBattery: false

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Poll Wi-Fi, Tailscale, Volume, and Battery cleanly every 4 seconds
    Process {
        id: statusPoll
        command: [
            "sh", "-c",
            "wifi=$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}'); " +
            "ts=$(tailscale status --json 2>/dev/null | sed -n 's/.*\"BackendState\":[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p' | head -n1); " +
            "vol=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true); " +
            "bat=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1 || true); " +
            "printf 'WIFI=%s\\nTS=%s\\nVOL=%s\\nBAT=%s\\n' \"$wifi\" \"$ts\" \"$vol\" \"$bat\""
        ]
        running: true

        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("WIFI=")) {
                    const s = line.slice(5).trim()
                    bar.wifiConnected = s.length > 0
                    bar.wifiSsid = s
                } else if (line.startsWith("TS=")) {
                    const ts = line.slice(3).trim()
                    bar.tailscaleState = ts.length > 0 ? ts : "Stopped"
                } else if (line.startsWith("VOL=")) {
                    const v = line.slice(4).trim()
                    bar.volumeMuted = v.indexOf("MUTED") !== -1
                    const m = v.match(/([0-9]+\.[0-9]+)/)
                    if (m) {
                        bar.volumePercent = Math.round(parseFloat(m[1]) * 100)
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
        id: tsToggleProc
        command: bar.pendingTsCmd
        onExited: statusPoll.running = true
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

        // Right: Tailscale, Wi-Fi, Bluetooth, Volume, Battery, Notifications, Power (icon-only)
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            // Tailscale Widget Icon (Omarchy 3x3 dot logo)
            Rectangle {
                implicitWidth: 28
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "tailscale" ? Theme.accent : (tsMouse.containsMouse ? Theme.surface : "transparent")
                border.width: ShellState.activeMenu === "tailscale" || tsMouse.containsMouse ? 1 : 0
                border.color: ShellState.activeMenu === "tailscale" ? Theme.accent : Theme.border

                TailscaleIcon {
                    anchors.centerIn: parent
                    iconSize: 13
                    color: ShellState.activeMenu === "tailscale" ? Theme.accentFg : (bar.tailscaleConnected ? Theme.fg : Theme.fgMuted)
                    badgeColor: Theme.red
                    badgeBorderColor: ShellState.activeMenu === "tailscale" ? Theme.accent : (tsMouse.containsMouse ? Theme.surface : Theme.bg)
                    crossed: !bar.tailscaleConnected && !bar.tailscaleNeedsLogin
                    warning: bar.tailscaleNeedsLogin
                }

                MouseArea {
                    id: tsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            bar.pendingTsCmd = bar.tailscaleConnected ? ["tailscale", "down"] : ["tailscale", "up"]
                            tsToggleProc.running = true
                        } else if (mouse.button === Qt.MiddleButton) {
                            statusPoll.running = true
                        } else {
                            ShellState.toggle("tailscale")
                        }
                    }
                }
            }

            // Wi-Fi Icon
            Rectangle {
                implicitWidth: 28
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "wifi" ? Theme.accent : (wifiMouse.containsMouse ? Theme.surface : "transparent")
                border.width: ShellState.activeMenu === "wifi" || wifiMouse.containsMouse ? 1 : 0
                border.color: ShellState.activeMenu === "wifi" ? Theme.accent : Theme.border

                Text {
                    anchors.centerIn: parent
                    text: "\uf1eb"
                    color: ShellState.activeMenu === "wifi" ? Theme.accentFg : (bar.wifiConnected ? Theme.fg : Theme.fgMuted)
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }

                MouseArea {
                    id: wifiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("wifi")
                }
            }

            // Bluetooth Icon
            Rectangle {
                readonly property bool btEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                implicitWidth: 28
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "bluetooth" ? Theme.accent : (btMouse.containsMouse ? Theme.surface : "transparent")
                border.width: ShellState.activeMenu === "bluetooth" || btMouse.containsMouse ? 1 : 0
                border.color: ShellState.activeMenu === "bluetooth" ? Theme.accent : Theme.border

                Text {
                    anchors.centerIn: parent
                    text: "\uf293"
                    color: ShellState.activeMenu === "bluetooth" ? Theme.accentFg : (parent.btEnabled ? Theme.fg : Theme.fgMuted)
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }

                MouseArea {
                    id: btMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("bluetooth")
                }
            }

            // Volume Icon
            Rectangle {
                implicitWidth: 28
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "volume" ? Theme.accent : (volMouse.containsMouse ? Theme.surface : "transparent")
                border.width: ShellState.activeMenu === "volume" || volMouse.containsMouse ? 1 : 0
                border.color: ShellState.activeMenu === "volume" ? Theme.accent : Theme.border

                Text {
                    anchors.centerIn: parent
                    text: bar.volumeMuted || bar.volumePercent === 0 ? "\uf026" : (bar.volumePercent <= 50 ? "\uf027" : "\uf028")
                    color: ShellState.activeMenu === "volume" ? Theme.accentFg : (bar.volumeMuted ? Theme.fgMuted : Theme.fg)
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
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

            // Battery (only visible on laptops)
            Rectangle {
                visible: bar.hasBattery
                implicitWidth: batText.implicitWidth + 12
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: "transparent"

                Text {
                    id: batText
                    anchors.centerIn: parent
                    text: "\uf240 " + bar.batteryText
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            // Notifications Bell Icon
            Rectangle {
                implicitWidth: 28
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "notifications" ? Theme.accent : (notifMouse.containsMouse ? Theme.surface : "transparent")
                border.width: ShellState.activeMenu === "notifications" || notifMouse.containsMouse ? 1 : 0
                border.color: ShellState.activeMenu === "notifications" ? Theme.accent : Theme.border

                Text {
                    anchors.centerIn: parent
                    text: ShellState.dnd ? "\uf1f6" : "\uf0f3"
                    color: ShellState.activeMenu === "notifications" ? Theme.accentFg : (ShellState.dnd ? Theme.fgMuted : Theme.fg)
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }

                // Subtle unread dot
                Rectangle {
                    visible: !ShellState.dnd && ShellState.notificationCount > 0 && ShellState.activeMenu !== "notifications"
                    width: 5
                    height: 5
                    radius: 3
                    color: Theme.accent
                    anchors {
                        top: parent.top
                        right: parent.right
                        topMargin: 4
                        rightMargin: 5
                    }
                }

                MouseArea {
                    id: notifMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggle("notifications")
                }
            }

            // Power Icon
            Rectangle {
                implicitWidth: 28
                implicitHeight: 24
                radius: Theme.radiusSmall
                color: ShellState.activeMenu === "power" ? Theme.accent : (powerMouse.containsMouse ? Theme.surface : "transparent")
                border.width: ShellState.activeMenu === "power" || powerMouse.containsMouse ? 1 : 0
                border.color: ShellState.activeMenu === "power" ? Theme.accent : Theme.border

                Text {
                    anchors.centerIn: parent
                    text: "\uf011"
                    color: ShellState.activeMenu === "power" ? Theme.accentFg : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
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

    // True center clock (12-hour format, clickable to open calendar)
    Rectangle {
        anchors.centerIn: parent
        implicitWidth: clockText.implicitWidth + 16
        implicitHeight: 24
        radius: Theme.radiusSmall
        color: ShellState.activeMenu === "calendar" ? Theme.accent : (clockMouse.containsMouse ? Theme.surface : "transparent")
        border.width: ShellState.activeMenu === "calendar" || clockMouse.containsMouse ? 1 : 0
        border.color: ShellState.activeMenu === "calendar" ? Theme.accent : Theme.border

        Text {
            id: clockText
            anchors.centerIn: parent
            text: Qt.formatDateTime(clock.date, "ddd MMM d  h:mm AP")
            color: ShellState.activeMenu === "calendar" ? Theme.accentFg : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.bold: true
        }

        MouseArea {
            id: clockMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.toggle("calendar")
        }
    }
}

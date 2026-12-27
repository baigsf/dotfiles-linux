import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.I3
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.SystemTray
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
    property real wsWheelAccum: 0
    property bool trayExpanded: false
    readonly property int trayCount: SystemTray.items.values.length

    function trayIconSource(icon) {
        if (!icon || icon.length === 0) return ""
        if (icon.indexOf("://") !== -1) return icon
        if (icon.startsWith("/")) return "file://" + icon
        return Quickshell.iconPath(icon, true)
    }

    function trayFallbackLabel(item) {
        const raw = (item && (item.title || item.tooltipTitle || item.id))
            ? (item.title || item.tooltipTitle || item.id)
            : "?"
        return raw.trim().length > 0 ? raw.trim().charAt(0).toUpperCase() : "?"
    }

    // Omarchy-style workspaces: persistent 1..5 plus any open higher/named workspaces
    readonly property var workspaceItems: {
        const wsList = I3.workspaces.values
        const byNum = {}
        const extras = []

        for (let i = 0; i < wsList.length; i++) {
            const ws = wsList[i]
            if (!ws) continue
            if (ws.number > 0) {
                byNum[ws.number] = ws
            } else {
                extras.push({
                    number: -1,
                    name: ws.name,
                    label: ws.name,
                    workspace: ws
                })
            }
        }

        const items = []
        for (let n = 1; n <= 5; n++) {
            const ws = byNum[n] || null
            items.push({
                number: n,
                name: ws ? ws.name : String(n),
                label: String(n),
                workspace: ws
            })
        }

        const higherNums = Object.keys(byNum)
            .map(k => parseInt(k, 10))
            .filter(n => n > 5)
            .sort((a, b) => a - b)

        for (let i = 0; i < higherNums.length; i++) {
            const n = higherNums[i]
            const ws = byNum[n]
            items.push({
                number: n,
                name: ws.name,
                label: n === 10 ? "0" : String(n),
                workspace: ws
            })
        }

        return items.concat(extras)
    }

    function switchWorkspace(item) {
        if (!item) return
        if (item.number > 0) {
            I3.dispatch("workspace number " + item.number)
        } else {
            I3.dispatch("workspace " + item.name)
        }
    }

    function scrollWorkspaces(angleDeltaY) {
        if (angleDeltaY === 0) return
        bar.wsWheelAccum += angleDeltaY
        const steps = bar.wsWheelAccum >= 120
            ? Math.floor(bar.wsWheelAccum / 120)
            : (bar.wsWheelAccum <= -120 ? Math.ceil(bar.wsWheelAccum / 120) : 0)
        if (steps === 0) return
        bar.wsWheelAccum -= steps * 120

        const items = bar.workspaceItems
        let idx = -1
        for (let i = 0; i < items.length; i++) {
            if (items[i].workspace && items[i].workspace.focused) {
                idx = i
                break
            }
        }
        if (idx === -1) return
        const nextIdx = Math.max(0, Math.min(items.length - 1, idx - steps))
        if (nextIdx !== idx) {
            bar.switchWorkspace(items[nextIdx])
        }
    }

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

            // Sway Workspaces (Omarchy-style: persistent 1..5, rounded square for active, dimmed numbers for empty)
            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: 2
                spacing: 2

                Repeater {
                    model: bar.workspaceItems

                    delegate: Item {
                        id: wsItem
                        required property var modelData
                        readonly property var ws: modelData.workspace
                        readonly property bool occupied: ws !== null
                        readonly property bool focused: ws !== null && ws.focused
                        readonly property bool urgent: ws !== null && ws.urgent

                        implicitWidth: Math.max(20, wsText.implicitWidth + 8)
                        implicitHeight: 24

                        Text {
                            id: wsText
                            anchors.centerIn: parent
                            // U+F14FB (nf-md-square_rounded / "󱓻") for active workspace, matching Omarchy
                            text: wsItem.focused ? "\uDB85\uDCFB" : wsItem.modelData.label
                            color: wsItem.urgent ? Theme.red : Theme.fg
                            opacity: (wsItem.focused || wsItem.occupied) ? 1.0 : (wsMouse.containsMouse ? 0.85 : 0.5)
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            scale: wsMouse.pressed ? 0.9 : 1.0
                            renderType: Text.NativeRendering

                            Behavior on opacity {
                                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                            }

                            Behavior on scale {
                                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                        }

                        MouseArea {
                            id: wsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bar.switchWorkspace(wsItem.modelData)
                            onWheel: wheel => bar.scrollWorkspaces(wheel.angleDelta.y)
                        }
                    }
                }
            }
        }

        // Spacer
        Item { Layout.fillWidth: true }

        // Right: System Tray (collapsible), Tailscale, Wi-Fi, Bluetooth, Volume, Battery, Notifications, Power (icon-only)
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            // Collapsible System Tray (inline drawer + side arrow)
            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Item {
                    id: trayDrawer
                    clip: true
                    implicitHeight: 24
                    implicitWidth: bar.trayExpanded ? trayPill.implicitWidth : 0
                    opacity: bar.trayExpanded ? 1.0 : 0.0
                    visible: implicitWidth > 0

                    Behavior on implicitWidth {
                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                    }

                    Behavior on opacity {
                        NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        id: trayPill
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: 24
                        implicitWidth: trayRow.implicitWidth + 8
                        radius: Theme.radiusSmall
                        color: Theme.bgAlt
                        border.width: 1
                        border.color: Theme.border

                        Row {
                            id: trayRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                visible: bar.trayCount === 0
                                text: "No tray apps"
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                leftPadding: 4
                                rightPadding: 4
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Repeater {
                                model: SystemTray.items

                                delegate: Rectangle {
                                    id: trayItem
                                    required property var modelData
                                    implicitWidth: 22
                                    implicitHeight: 20
                                    radius: 4
                                    color: trayItemMouse.containsMouse ? Theme.surface : "transparent"

                                    Image {
                                        id: trayIcon
                                        anchors.centerIn: parent
                                        width: 15
                                        height: 15
                                        source: bar.trayIconSource(trayItem.modelData.icon)
                                        sourceSize.width: 32
                                        sourceSize.height: 32
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                        asynchronous: true
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: trayIcon.status !== Image.Ready
                                        text: bar.trayFallbackLabel(trayItem.modelData)
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        font.bold: true
                                    }

                                    Rectangle {
                                        visible: trayItem.modelData.status === Status.NeedsAttention
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: Theme.accent
                                        anchors {
                                            top: parent.top
                                            right: parent.right
                                            topMargin: 2
                                            rightMargin: 2
                                        }
                                    }

                                    MouseArea {
                                        id: trayItemMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.RightButton) {
                                                if (trayItem.modelData.hasMenu) {
                                                    const pos = trayItem.mapToItem(null, 0, trayItem.height + 6)
                                                    trayItem.modelData.display(bar, Math.round(pos.x), Math.round(pos.y))
                                                }
                                            } else if (mouse.button === Qt.MiddleButton) {
                                                trayItem.modelData.secondaryActivate()
                                            } else {
                                                if (trayItem.modelData.onlyMenu && trayItem.modelData.hasMenu) {
                                                    const pos = trayItem.mapToItem(null, 0, trayItem.height + 6)
                                                    trayItem.modelData.display(bar, Math.round(pos.x), Math.round(pos.y))
                                                } else {
                                                    trayItem.modelData.activate()
                                                }
                                            }
                                        }
                                        onWheel: wheel => trayItem.modelData.scroll(wheel.angleDelta.y, false)
                                    }
                                }
                            }
                        }
                    }
                }

                // Side arrow toggle button
                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: Theme.radiusSmall
                    color: bar.trayExpanded ? Theme.surface : (trayToggleMouse.containsMouse ? Theme.surface : "transparent")
                    border.width: bar.trayExpanded || trayToggleMouse.containsMouse ? 1 : 0
                    border.color: bar.trayExpanded ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: bar.trayExpanded ? "\uf054" : "\uf053"
                        color: bar.trayExpanded ? Theme.accent : (bar.trayCount > 0 ? Theme.fg : Theme.fgMuted)
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }

                    // Subtle dot when tray apps are running while collapsed
                    Rectangle {
                        visible: !bar.trayExpanded && bar.trayCount > 0
                        width: 4
                        height: 4
                        radius: 2
                        color: Theme.accent
                        anchors {
                            top: parent.top
                            right: parent.right
                            topMargin: 4
                            rightMargin: 4
                        }
                    }

                    MouseArea {
                        id: trayToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.trayExpanded = !bar.trayExpanded
                    }
                }
            }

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

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: btMenu
    readonly property bool isOpen: ShellState.activeMenu === "bluetooth"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:bluetooth"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property bool powered: true
    property bool scanning: false
    property bool busy: false
    property string statusMsg: ""
    property var devices: []
    property var pendingCmd: []

    function refreshDevices() {
        pollProc.running = true
    }

    onIsOpenChanged: {
        if (isOpen) {
            statusMsg = ""
            refreshDevices()
            btKeyTrap.forceActiveFocus()
        } else {
            if (scanProc.running) scanProc.running = false
            scanning = false
        }
    }

    Timer {
        interval: 3000
        running: btMenu.isOpen && btMenu.scanning
        repeat: true
        onTriggered: btMenu.refreshDevices()
    }

    // Query adapter state + all devices directly via bluetoothctl (exact same backend as CLI)
    Process {
        id: pollProc
        command: [
            "python3", "-c",
            "import json, re, subprocess\n" +
            "def run(args):\n" +
            "    try:\n" +
            "        return subprocess.check_output(args, text=True, stderr=subprocess.DEVNULL, timeout=4)\n" +
            "    except Exception:\n" +
            "        return ''\n" +
            "show = run(['bluetoothctl', 'show'])\n" +
            "powered = 'Powered: yes' in show\n" +
            "discovering = 'Discovering: yes' in show\n" +
            "devs = []\n" +
            "if powered:\n" +
            "    raw = run(['bluetoothctl', 'devices'])\n" +
            "    for line in raw.splitlines():\n" +
            "        m = re.match(r'^Device\\s+([0-9A-Fa-f:]{17})\\s+(.*)$', line.strip())\n" +
            "        if not m: continue\n" +
            "        mac, name = m.group(1), m.group(2).strip()\n" +
            "        info = run(['bluetoothctl', 'info', mac])\n" +
            "        connected = 'Connected: yes' in info\n" +
            "        paired = 'Paired: yes' in info\n" +
            "        # Hide unnamed random BLE MAC-only beacons unless paired/connected\n" +
            "        mac_dash = mac.replace(':', '-')\n" +
            "        if not connected and not paired and (not name or name == mac or name == mac_dash):\n" +
            "            continue\n" +
            "        bm = re.search(r'Battery Percentage:.*\\((\\d+)\\)', info)\n" +
            "        battery = int(bm.group(1)) if bm else -1\n" +
            "        devs.append({'mac': mac, 'name': name or mac, 'connected': connected, 'paired': paired, 'battery': battery})\n" +
            "    devs.sort(key=lambda d: (0 if d['connected'] else (1 if d['paired'] else 2), d['name'].lower()))\n" +
            "print(json.dumps({'powered': powered, 'discovering': discovering, 'devices': devs}))\n"
        ]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line)
                    btMenu.powered = !!data.powered
                    btMenu.devices = data.devices || []
                } catch (e) {}
            }
        }
    }

    Process {
        id: scanProc
        command: ["bluetoothctl", "--timeout", "10", "scan", "on"]
        onExited: {
            btMenu.scanning = false
            btMenu.refreshDevices()
        }
    }

    Process {
        id: actionProc
        command: btMenu.pendingCmd
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim()
                if (s.indexOf("Failed") !== -1 || s.indexOf("successful") !== -1) {
                    btMenu.statusMsg = s
                }
            }
        }
        onExited: exitCode => {
            btMenu.busy = false
            if (exitCode === 0 && btMenu.statusMsg.indexOf("Failed") === -1) {
                btMenu.statusMsg = "Done"
            } else if (btMenu.statusMsg.indexOf("Failed") === -1) {
                btMenu.statusMsg = "Failed — put device in pairing mode and retry"
            }
            btMenu.refreshDevices()
        }
    }

    function runAction(label, cmdStr) {
        if (busy) return
        busy = true
        statusMsg = label
        pendingCmd = ["sh", "-c", cmdStr]
        actionProc.running = true
    }

    function togglePower() {
        runAction(powered ? "Turning Bluetooth off..." : "Turning Bluetooth on...", "bluetoothctl power " + (powered ? "off" : "on"))
    }

    function toggleScan() {
        if (scanning) {
            scanProc.running = false
            scanning = false
        } else {
            scanning = true
            statusMsg = "Scanning for 10s..."
            scanProc.running = true
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 470
        height: 460
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        Item {
            id: btKeyTrap
            focus: btMenu.isOpen
            Keys.onEscapePressed: ShellState.close()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "\uf293  BLUETOOTH"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                // Scan toggle
                Rectangle {
                    visible: btMenu.powered
                    implicitWidth: 74
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: btMenu.scanning ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: btMenu.scanning ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: btMenu.scanning ? "Stop" : "Scan"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: btMenu.toggleScan()
                    }
                }

                // Power toggle
                Rectangle {
                    implicitWidth: 62
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: btMenu.powered ? Theme.accent : Theme.bgAlt
                    border.width: 1
                    border.color: btMenu.powered ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: btMenu.powered ? "ON" : "OFF"
                        color: btMenu.powered ? Theme.accentFg : Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: btMenu.togglePower()
                    }
                }
            }

            // Device list
            ListView {
                id: devList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: btMenu.powered ? btMenu.devices : []

                delegate: Rectangle {
                    required property var modelData
                    width: devList.width
                    height: 48
                    radius: Theme.radiusSmall
                    color: modelData.connected ? Theme.surface : (dMouse.containsMouse ? Theme.bgAlt : "transparent")
                    border.width: modelData.connected ? 1 : 0
                    border.color: Theme.accent

                    MouseArea {
                        id: dMouse
                        anchors.fill: parent
                        z: -1
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: modelData.connected ? "●" : (modelData.paired ? "◐" : "○")
                            color: modelData.connected ? Theme.accent : Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: modelData.connected
                                elide: Text.ElideRight
                            }
                            Text {
                                text: {
                                    let parts = []
                                    if (modelData.connected) parts.push("Connected")
                                    else if (modelData.paired) parts.push("Paired")
                                    else parts.push("Available")
                                    if (modelData.battery >= 0) parts.push(modelData.battery + "%")
                                    return parts.join(" · ")
                                }
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        // Forget / Remove button for paired devices (fixes br-connection-key-missing)
                        Rectangle {
                            visible: modelData.paired
                            implicitWidth: 26
                            implicitHeight: 26
                            radius: Theme.radiusSmall
                            color: remMouse.containsMouse ? Theme.surface : Theme.bgAlt
                            border.width: 1
                            border.color: Theme.border
                            opacity: btMenu.busy ? 0.6 : 1.0

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: remMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    btMenu.runAction("Forgetting " + modelData.name + "...", "bluetoothctl remove '" + modelData.mac + "'")
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: 88
                            implicitHeight: 26
                            radius: Theme.radiusSmall
                            color: modelData.connected ? Theme.bgAlt : Theme.accent
                            border.width: 1
                            border.color: modelData.connected ? Theme.border : Theme.accent
                            opacity: btMenu.busy ? 0.6 : 1.0

                            Text {
                                anchors.centerIn: parent
                                text: modelData.connected ? "Disconnect" : (modelData.paired ? "Connect" : "Pair")
                                color: modelData.connected ? Theme.fg : Theme.accentFg
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: !modelData.connected
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const mac = modelData.mac
                                    const label = modelData.name
                                    if (modelData.connected) {
                                        btMenu.runAction("Disconnecting " + label + "...", "bluetoothctl disconnect '" + mac + "'")
                                    } else if (modelData.paired) {
                                        btMenu.runAction("Connecting " + label + "...", "bluetoothctl trust '" + mac + "' && bluetoothctl connect '" + mac + "'")
                                    } else {
                                        btMenu.runAction("Pairing & connecting " + label + "...", "bluetoothctl --timeout 15 pair '" + mac + "' && bluetoothctl trust '" + mac + "' && sleep 1 && bluetoothctl connect '" + mac + "'")
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: !btMenu.powered || btMenu.devices.length === 0
                    anchors.centerIn: parent
                    text: !btMenu.powered ? "Bluetooth is turned off" : "No devices found — click Scan"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: btMenu.statusMsg.length > 0
                        ? btMenu.statusMsg
                        : (btMenu.scanning ? "Scanning for nearby devices..." : "Powered by bluetoothctl")
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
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

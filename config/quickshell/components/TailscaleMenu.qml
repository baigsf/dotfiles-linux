import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: tsMenu
    readonly property bool isOpen: ShellState.activeMenu === "tailscale"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.35)

    WlrLayershell.namespace: "quickshell:tailscale"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string backendState: "Stopped"
    property bool connected: backendState === "Running"
    property bool needsLogin: backendState === "NeedsLogin"
    property string selfIp: ""
    property string selfName: ""
    property string tailnetName: ""
    property string authUrl: ""
    property var peers: []
    property string statusMsg: ""
    property bool busy: false
    property var pendingCmd: []

    function refreshStatus() {
        pollTsProc.running = true
    }

    onIsOpenChanged: {
        if (isOpen) {
            statusMsg = ""
            refreshStatus()
            tsKeyTrap.forceActiveFocus()
        }
    }

    Process {
        id: pollTsProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "try:\n" +
            "    raw = subprocess.check_output(['tailscale', 'status', '--json'], text=True, stderr=subprocess.DEVNULL, timeout=4)\n" +
            "    d = json.loads(raw)\n" +
            "except Exception:\n" +
            "    print(json.dumps({'state': 'Unavailable'})); raise SystemExit\n" +
            "def ts_name(node, fallback=''):\n" +
            "    dns = (node.get('DNSName') or '').rstrip('.').split('.')[0]\n" +
            "    host = (node.get('HostName') or '').strip()\n" +
            "    if dns:\n" +
            "        return dns\n" +
            "    if host and host.lower() != 'localhost':\n" +
            "        return host\n" +
            "    return fallback or host\n" +
            "s = d.get('Self') or {}\n" +
            "ips = s.get('TailscaleIPs') or []\n" +
            "ip = next((x for x in ips if '.' in x), ips[0] if ips else '')\n" +
            "peers = []\n" +
            "for p in (d.get('Peer') or {}).values():\n" +
            "    pips = p.get('TailscaleIPs') or []\n" +
            "    pip = next((x for x in pips if '.' in x), pips[0] if pips else '')\n" +
            "    peers.append({\n" +
            "        'name': ts_name(p, pip),\n" +
            "        'ip': pip,\n" +
            "        'online': bool(p.get('Online', False)),\n" +
            "        'os': p.get('OS', '')\n" +
            "    })\n" +
            "peers.sort(key=lambda x: (0 if x['online'] else 1, x['name'].lower()))\n" +
            "print(json.dumps({\n" +
            "    'state': d.get('BackendState', 'Stopped'),\n" +
            "    'selfIp': ip,\n" +
            "    'selfName': ts_name(s, ip),\n" +
            "    'tailnet': (d.get('CurrentTailnet') or {}).get('Name', ''),\n" +
            "    'authUrl': d.get('AuthURL', ''),\n" +
            "    'peers': peers\n" +
            "}))\n"
        ]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line)
                    tsMenu.backendState = data.state || "Stopped"
                    tsMenu.selfIp = data.selfIp || ""
                    tsMenu.selfName = data.selfName || ""
                    tsMenu.tailnetName = data.tailnet || ""
                    tsMenu.authUrl = data.authUrl || ""
                    tsMenu.peers = data.peers || []
                } catch (e) {}
            }
        }
    }

    Process {
        id: tsActionProc
        command: tsMenu.pendingCmd
        onExited: exitCode => {
            tsMenu.busy = false
            if (exitCode !== 0 && tsMenu.statusMsg.indexOf("Copied") === -1) {
                tsMenu.statusMsg = "Run `sudo tailscale up` once in terminal to authenticate"
            } else if (tsMenu.statusMsg.indexOf("Copied") === -1) {
                tsMenu.statusMsg = ""
            }
            tsMenu.refreshStatus()
        }
    }

    function runAction(label, cmd) {
        if (busy) return
        busy = true
        statusMsg = label
        pendingCmd = cmd
        tsActionProc.running = true
    }

    function copyText(text, label) {
        if (!text || text.length === 0) return
        Quickshell.execDetached(["sh", "-c", "printf '%s' '" + text + "' | wl-copy"])
        statusMsg = "Copied " + label + " (" + text + ")"
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 390
        implicitHeight: Math.min(500, tsCol.implicitHeight + 28)
        anchors {
            top: parent.top
            right: parent.right
            topMargin: 44
            rightMargin: 12
        }
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        Item {
            id: tsKeyTrap
            focus: tsMenu.isOpen
            Keys.onEscapePressed: ShellState.close()
        }

        ColumnLayout {
            id: tsCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 14
            }
            spacing: 10

            // Header + ON/OFF toggle
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    spacing: 8

                    TailscaleIcon {
                        iconSize: 13
                        color: tsMenu.connected ? Theme.fg : Theme.fgMuted
                        badgeColor: Theme.red
                        badgeBorderColor: Theme.bg
                        crossed: !tsMenu.connected && !tsMenu.needsLogin
                        warning: tsMenu.needsLogin
                    }

                    Text {
                        text: "TAILSCALE"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: 62
                    implicitHeight: 24
                    radius: Theme.radiusSmall
                    color: tsMenu.connected ? Theme.accent : Theme.bgAlt
                    border.width: 1
                    border.color: tsMenu.connected ? Theme.accent : Theme.border
                    opacity: tsMenu.busy ? 0.6 : 1.0

                    Text {
                        anchors.centerIn: parent
                        text: tsMenu.connected ? "ON" : "OFF"
                        color: tsMenu.connected ? Theme.accentFg : Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (tsMenu.connected) {
                                tsMenu.runAction("Disconnecting Tailscale...", ["tailscale", "down"])
                            } else {
                                tsMenu.runAction("Connecting Tailscale...", ["tailscale", "up"])
                            }
                        }
                    }
                }
            }

            // Self device card (click to copy IP)
            Rectangle {
                visible: tsMenu.selfIp.length > 0
                Layout.fillWidth: true
                implicitHeight: 46
                radius: Theme.radiusSmall
                color: selfMouse.containsMouse ? Theme.surface : Theme.bgAlt
                border.width: 1
                border.color: tsMenu.connected ? Theme.accent : Theme.border

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: tsMenu.selfName + (tsMenu.tailnetName.length > 0 ? (" · " + tsMenu.tailnetName) : "")
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            text: tsMenu.selfIp
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    Text {
                        text: "Copy IP"
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }

                MouseArea {
                    id: selfMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tsMenu.copyText(tsMenu.selfIp, tsMenu.selfName)
                }
            }

            // Needs login hint
            Rectangle {
                visible: tsMenu.needsLogin
                Layout.fillWidth: true
                implicitHeight: 44
                radius: Theme.radiusSmall
                color: Theme.bgAlt
                border.width: 1
                border.color: Theme.accent

                Text {
                    anchors.centerIn: parent
                    text: tsMenu.authUrl.length > 0 ? "Click to open Tailscale login in browser" : "Run `tailscale up` in terminal to sign in"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (tsMenu.authUrl.length > 0) {
                            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/launch-browser", tsMenu.authUrl])
                            ShellState.close()
                        }
                    }
                }
            }

            // Peers list
            ListView {
                id: peerList
                visible: tsMenu.connected && tsMenu.peers.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(240, tsMenu.peers.length * 40)
                clip: true
                spacing: 4
                model: tsMenu.peers

                delegate: Rectangle {
                    required property var modelData
                    width: peerList.width
                    height: 36
                    radius: Theme.radiusSmall
                    color: pMouse.containsMouse ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: modelData.online ? "●" : "○"
                            color: modelData.online ? Theme.accent : Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.name
                            color: modelData.online ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: modelData.online
                            elide: Text.ElideRight
                        }

                        Text {
                            text: modelData.ip
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: pMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tsMenu.copyText(modelData.ip, modelData.name)
                    }
                }
            }

            // Footer status
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: tsMenu.statusMsg.length > 0
                        ? tsMenu.statusMsg
                        : (tsMenu.connected ? "Click any peer to copy its IP" : ("State: " + tsMenu.backendState))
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

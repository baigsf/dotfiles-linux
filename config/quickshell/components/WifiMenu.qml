import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: wifiMenu
    readonly property bool isOpen: ShellState.activeMenu === "wifi"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:wifi"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property bool radioEnabled: true
    property bool scanning: false
    property string statusMsg: ""
    property var networks: []
    property var _scanBuffer: []

    // Password prompt state
    property string targetSsid: ""
    property string passwordText: ""
    property bool showPasswordPrompt: false

    // Pending connect/disconnect command
    property var pendingCmd: []

    onIsOpenChanged: {
        if (isOpen) {
            showPasswordPrompt = false
            passwordText = ""
            statusMsg = ""
            refreshWifi(false)
            keyTrap.forceActiveFocus()
        }
    }

    function refreshWifi(rescan) {
        scanning = true
        _scanBuffer = []
        statusMsg = rescan ? "Scanning..." : "Loading..."
        radioCheckProc.running = true
        if (rescan) {
            rescanProc.running = true
        } else {
            listProc.running = true
        }
    }

    Process {
        id: radioCheckProc
        command: ["nmcli", "radio", "wifi"]
        stdout: SplitParser {
            onRead: line => {
                wifiMenu.radioEnabled = line.trim().toLowerCase() === "enabled"
            }
        }
    }

    Process {
        id: rescanProc
        command: ["nmcli", "dev", "wifi", "rescan"]
        onExited: listProc.running = true
    }

    Process {
        id: listProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list"]
        stdout: SplitParser {
            onRead: line => {
                if (!line || line.trim().length === 0) return
                // Format: *:MySSID:82:WPA2
                const parts = line.split(":")
                if (parts.length < 4) return
                const inUse = parts[0].trim() === "*"
                const ssid = parts[1].trim()
                const signal = parseInt(parts[2].trim(), 10) || 0
                const security = parts.slice(3).join(":").trim()
                if (ssid.length === 0) return

                // Deduplicate by SSID keeping highest signal / active one
                let found = false
                for (let i = 0; i < wifiMenu._scanBuffer.length; i++) {
                    if (wifiMenu._scanBuffer[i].ssid === ssid) {
                        if (inUse || signal > wifiMenu._scanBuffer[i].signal) {
                            wifiMenu._scanBuffer[i] = { inUse: inUse, ssid: ssid, signal: signal, security: security }
                        }
                        found = true
                        break
                    }
                }
                if (!found) {
                    wifiMenu._scanBuffer.push({ inUse: inUse, ssid: ssid, signal: signal, security: security })
                }
            }
        }
        onExited: {
            wifiMenu._scanBuffer.sort((a, b) => {
                if (a.inUse !== b.inUse) return a.inUse ? -1 : 1
                return b.signal - a.signal
            })
            wifiMenu.networks = wifiMenu._scanBuffer.slice()
            wifiMenu.scanning = false
            wifiMenu.statusMsg = ""
        }
    }

    Process {
        id: actionProc
        command: wifiMenu.pendingCmd
        onExited: exitCode => {
            if (exitCode === 0) {
                wifiMenu.statusMsg = "Done"
                wifiMenu.showPasswordPrompt = false
                wifiMenu.passwordText = ""
            } else {
                wifiMenu.statusMsg = "Connection failed (check password)"
            }
            wifiMenu.refreshWifi(false)
        }
    }

    function toggleRadio() {
        pendingCmd = ["nmcli", "radio", "wifi", radioEnabled ? "off" : "on"]
        statusMsg = radioEnabled ? "Disabling Wi-Fi..." : "Enabling Wi-Fi..."
        actionProc.running = true
    }

    function connectToNetwork(net) {
        if (net.inUse) {
            // Disconnect active connection
            pendingCmd = ["nmcli", "con", "down", "id", net.ssid]
            statusMsg = "Disconnecting " + net.ssid + "..."
            actionProc.running = true
            return
        }

        const secured = net.security && net.security !== "--" && net.security.length > 0
        if (secured) {
            targetSsid = net.ssid
            passwordText = ""
            showPasswordPrompt = true
            passInput.forceActiveFocus()
        } else {
            pendingCmd = ["nmcli", "dev", "wifi", "connect", net.ssid]
            statusMsg = "Connecting to " + net.ssid + "..."
            actionProc.running = true
        }
    }

    function submitPassword() {
        if (targetSsid.length === 0) return
        if (passwordText.length > 0) {
            pendingCmd = ["nmcli", "dev", "wifi", "connect", targetSsid, "password", passwordText]
        } else {
            // Try saved profile
            pendingCmd = ["nmcli", "dev", "wifi", "connect", targetSsid]
        }
        statusMsg = "Connecting to " + targetSsid + "..."
        actionProc.running = true
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 460
        height: 460
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        Item {
            id: keyTrap
            focus: wifiMenu.isOpen && !wifiMenu.showPasswordPrompt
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
                    text: "\uf1eb  WI-FI"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                // Rescan button
                Rectangle {
                    implicitWidth: 68
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: scanMouse.containsMouse ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: wifiMenu.scanning ? "..." : "Rescan"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: scanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiMenu.refreshWifi(true)
                    }
                }

                // Power toggle
                Rectangle {
                    implicitWidth: 62
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: wifiMenu.radioEnabled ? Theme.accent : Theme.bgAlt
                    border.width: 1
                    border.color: wifiMenu.radioEnabled ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: wifiMenu.radioEnabled ? "ON" : "OFF"
                        color: wifiMenu.radioEnabled ? Theme.accentFg : Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiMenu.toggleRadio()
                    }
                }
            }

            // Inline password prompt for secured networks
            Rectangle {
                visible: wifiMenu.showPasswordPrompt
                Layout.fillWidth: true
                implicitHeight: 82
                radius: Theme.radiusSmall
                color: Theme.bgAlt
                border.width: 1
                border.color: Theme.accent

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    Text {
                        text: "Connect to " + wifiMenu.targetSsid + " (leave blank if saved)"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: Theme.radiusSmall
                            color: Theme.bg
                            border.width: 1
                            border.color: Theme.border

                            TextInput {
                                id: passInput
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                text: wifiMenu.passwordText
                                onTextChanged: wifiMenu.passwordText = text
                                Keys.onReturnPressed: wifiMenu.submitPassword()
                                Keys.onEnterPressed: wifiMenu.submitPassword()
                                Keys.onEscapePressed: {
                                    wifiMenu.showPasswordPrompt = false
                                    keyTrap.forceActiveFocus()
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: 74
                            implicitHeight: 30
                            radius: Theme.radiusSmall
                            color: Theme.accent

                            Text {
                                anchors.centerIn: parent
                                text: "Connect"
                                color: Theme.accentFg
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wifiMenu.submitPassword()
                            }
                        }
                    }
                }
            }

            // Network list
            ListView {
                id: netList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: wifiMenu.radioEnabled ? wifiMenu.networks : []

                delegate: Rectangle {
                    required property var modelData
                    width: netList.width
                    height: 42
                    radius: Theme.radiusSmall
                    color: modelData.inUse ? Theme.surface : (nMouse.containsMouse ? Theme.bgAlt : "transparent")
                    border.width: modelData.inUse ? 1 : 0
                    border.color: Theme.accent

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: modelData.inUse ? "●" : "○"
                            color: modelData.inUse ? Theme.accent : Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                Layout.fillWidth: true
                                text: modelData.ssid
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: modelData.inUse
                                elide: Text.ElideRight
                            }
                            Text {
                                text: (modelData.inUse ? "Connected · " : "") + (modelData.security && modelData.security !== "--" ? modelData.security : "Open")
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            text: modelData.signal + "%"
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: nMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiMenu.connectToNetwork(modelData)
                    }
                }

                Text {
                    visible: !wifiMenu.radioEnabled || (wifiMenu.networks.length === 0 && !wifiMenu.scanning)
                    anchors.centerIn: parent
                    text: wifiMenu.radioEnabled ? "No Wi-Fi networks found" : "Wi-Fi is turned off"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }

            // Status footer
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: wifiMenu.statusMsg.length > 0 ? wifiMenu.statusMsg : "Click network to connect / disconnect"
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

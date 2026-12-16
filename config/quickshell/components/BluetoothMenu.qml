import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Io
import ".."

PanelWindow {
    id: btMenu
    readonly property bool isOpen: ShellState.activeMenu === "bluetooth"
    readonly property var adapter: Bluetooth.defaultAdapter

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

    property string statusMsg: ""
    property var pendingCmd: []

    // Sort: Connected first, then Paired, then named available devices
    readonly property var sortedDevices: {
        if (!adapter || !adapter.enabled || !adapter.devices) return []
        const raw = adapter.devices.values || []
        let list = []
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i]
            if (!d) continue
            // Hide unnamed random BLE beacons unless paired/connected
            const hasName = d.name && d.name.trim().length > 0 && d.name !== d.address
            if (!d.connected && !d.paired && !hasName) continue
            list.push(d)
        }
        list.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            return (a.name || a.address || "").localeCompare(b.name || b.address || "")
        })
        return list
    }

    onIsOpenChanged: {
        if (isOpen) {
            statusMsg = ""
            btKeyTrap.forceActiveFocus()
        } else if (adapter && adapter.discovering) {
            adapter.discovering = false
        }
    }

    Process {
        id: btActionProc
        command: btMenu.pendingCmd
        onExited: exitCode => {
            btMenu.statusMsg = exitCode === 0 ? "Done" : "Action failed — ensure device is in pairing mode"
        }
    }

    function runBtCommand(label, shellCmd) {
        statusMsg = label
        pendingCmd = ["sh", "-c", shellCmd]
        btActionProc.running = true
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
                    visible: btMenu.adapter !== null && btMenu.adapter.enabled
                    implicitWidth: 74
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: (btMenu.adapter && btMenu.adapter.discovering) ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: (btMenu.adapter && btMenu.adapter.discovering) ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: (btMenu.adapter && btMenu.adapter.discovering) ? "Stop" : "Scan"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (btMenu.adapter) {
                                btMenu.adapter.discovering = !btMenu.adapter.discovering
                            }
                        }
                    }
                }

                // Power toggle
                Rectangle {
                    visible: btMenu.adapter !== null
                    implicitWidth: 62
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: (btMenu.adapter && btMenu.adapter.enabled) ? Theme.accent : Theme.bgAlt
                    border.width: 1
                    border.color: (btMenu.adapter && btMenu.adapter.enabled) ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: (btMenu.adapter && btMenu.adapter.enabled) ? "ON" : "OFF"
                        color: (btMenu.adapter && btMenu.adapter.enabled) ? Theme.accentFg : Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (btMenu.adapter) {
                                btMenu.adapter.enabled = !btMenu.adapter.enabled
                            }
                        }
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
                model: btMenu.sortedDevices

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
                                text: modelData.name || modelData.address || "Unknown device"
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
                                    if (modelData.batteryAvailable) {
                                        parts.push(Math.round(modelData.battery * 100) + "%")
                                    }
                                    return parts.join(" · ")
                                }
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        Rectangle {
                            implicitWidth: 88
                            implicitHeight: 26
                            radius: Theme.radiusSmall
                            color: modelData.connected ? Theme.bgAlt : Theme.accent
                            border.width: 1
                            border.color: modelData.connected ? Theme.border : Theme.accent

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
                                    const mac = modelData.address
                                    const label = modelData.name || mac
                                    if (modelData.connected) {
                                        btMenu.runBtCommand("Disconnecting " + label + "...", "bluetoothctl disconnect '" + mac + "'")
                                    } else if (modelData.paired) {
                                        btMenu.runBtCommand("Connecting " + label + "...", "bluetoothctl trust '" + mac + "' && bluetoothctl connect '" + mac + "'")
                                    } else {
                                        btMenu.runBtCommand("Pairing & connecting " + label + "...", "bluetoothctl pair '" + mac + "' && bluetoothctl trust '" + mac + "' && sleep 1 && bluetoothctl connect '" + mac + "'")
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: !btMenu.adapter || !btMenu.adapter.enabled || devList.count === 0
                    anchors.centerIn: parent
                    text: !btMenu.adapter
                        ? "No Bluetooth adapter detected"
                        : (!btMenu.adapter.enabled ? "Bluetooth is turned off" : "No devices yet — click Scan")
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: btMenu.statusMsg.length > 0
                        ? btMenu.statusMsg
                        : ((btMenu.adapter && btMenu.adapter.discovering) ? "Scanning for nearby devices..." : "Powered by BlueZ")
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

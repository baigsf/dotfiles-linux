import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: volumeMenu
    readonly property bool isOpen: ShellState.activeMenu === "volume"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.35)

    WlrLayershell.namespace: "quickshell:volume"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property int volumePercent: 50
    property bool muted: false
    property int micPercent: 50
    property bool micMuted: false
    property var outputDevices: []
    property var inputDevices: []
    property var pendingCmd: []

    function refreshAll() {
        pollVolProc.running = true
        pollDevicesProc.running = true
    }

    onIsOpenChanged: {
        if (isOpen) {
            refreshAll()
            volKeyTrap.forceActiveFocus()
        }
    }

    Process {
        id: pollVolProc
        command: [
            "sh", "-c",
            "printf 'OUT=%s\\nIN=%s\\n' \"$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)\" \"$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null || true)\""
        ]
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("OUT=")) {
                    const v = line.slice(4)
                    volumeMenu.muted = v.indexOf("MUTED") !== -1
                    const m = v.match(/([0-9]+\.[0-9]+)/)
                    if (m) volumeMenu.volumePercent = Math.max(0, Math.min(150, Math.round(parseFloat(m[1]) * 100)))
                } else if (line.startsWith("IN=")) {
                    const v = line.slice(3)
                    volumeMenu.micMuted = v.indexOf("MUTED") !== -1
                    const m = v.match(/([0-9]+\.[0-9]+)/)
                    if (m) volumeMenu.micPercent = Math.max(0, Math.min(150, Math.round(parseFloat(m[1]) * 100)))
                }
            }
        }
    }

    Process {
        id: pollDevicesProc
        command: [
            "python3", "-c",
            "import json, re, subprocess\n" +
            "out = subprocess.check_output(['wpctl', 'status'], text=True, stderr=subprocess.DEVNULL)\n" +
            "section = None\n" +
            "sub = None\n" +
            "sinks, sources = [], []\n" +
            "for line in out.splitlines():\n" +
            "    s = line.strip()\n" +
            "    if s == 'Audio': section = 'audio'; sub = None; continue\n" +
            "    if s in ('Video', 'Settings'): section = None; sub = None; continue\n" +
            "    if section != 'audio': continue\n" +
            "    if 'Sinks:' in line: sub = 'sinks'; continue\n" +
            "    if 'Sources:' in line: sub = 'sources'; continue\n" +
            "    if any(k in line for k in ('Devices:', 'Endpoints:', 'Filters:', 'Streams:')):\n" +
            "        sub = None; continue\n" +
            "    if sub in ('sinks', 'sources'):\n" +
            "        m = re.search(r'(\\*?)\\s*(\\d+)\\.\\s+(.+?)(?:\\s+\\[vol:.*)?$', line)\n" +
            "        if m:\n" +
            "            item = {'id': m.group(2), 'name': m.group(3).strip(), 'active': m.group(1) == '*'}\n" +
            "            (sinks if sub == 'sinks' else sources).append(item)\n" +
            "print(json.dumps({'sinks': sinks, 'sources': sources}))\n"
        ]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line)
                    volumeMenu.outputDevices = data.sinks || []
                    volumeMenu.inputDevices = data.sources || []
                } catch (e) {}
            }
        }
    }

    Process {
        id: volActionProc
        command: volumeMenu.pendingCmd
        onExited: volumeMenu.refreshAll()
    }

    function setOutputPercent(pct) {
        const clamped = Math.max(0, Math.min(150, Math.round(pct)))
        volumePercent = clamped
        pendingCmd = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", clamped + "%"]
        volActionProc.running = true
    }

    function setMicPercent(pct) {
        const clamped = Math.max(0, Math.min(150, Math.round(pct)))
        micPercent = clamped
        pendingCmd = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", clamped + "%"]
        volActionProc.running = true
    }

    function stepOutput(delta) {
        setOutputPercent(volumePercent + delta)
    }

    function toggleMute() {
        pendingCmd = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
        volActionProc.running = true
    }

    function toggleMicMute() {
        pendingCmd = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]
        volActionProc.running = true
    }

    function selectDevice(id) {
        pendingCmd = ["wpctl", "set-default", id]
        volActionProc.running = true
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 380
        implicitHeight: Math.min(560, volCol.implicitHeight + 28)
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
            id: volKeyTrap
            focus: volumeMenu.isOpen
            Keys.onEscapePressed: ShellState.close()
            Keys.onLeftPressed: volumeMenu.stepOutput(-5)
            Keys.onRightPressed: volumeMenu.stepOutput(5)
            Keys.onSpacePressed: volumeMenu.toggleMute()
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 14
            contentHeight: volCol.implicitHeight
            clip: true

            ColumnLayout {
                id: volCol
                width: parent.width
                spacing: 12

                // Output Volume Header
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "\uf028  OUTPUT"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: volumeMenu.muted ? "Muted" : (volumeMenu.volumePercent + "%")
                        color: volumeMenu.muted ? Theme.fgMuted : Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                // Output Volume Slider
                Item {
                    id: sliderTrack
                    Layout.fillWidth: true
                    implicitHeight: 22

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 8
                        radius: 4
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        Rectangle {
                            height: parent.height
                            width: Math.max(0, Math.min(parent.width, parent.width * (Math.min(volumeMenu.volumePercent, 100) / 100.0)))
                            radius: 4
                            color: volumeMenu.muted ? Theme.fgMuted : Theme.accent
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function updateFromMouse(mx) {
                            const pct = Math.round((mx / sliderTrack.width) * 100)
                            volumeMenu.setOutputPercent(Math.max(0, Math.min(100, pct)))
                        }
                        onPressed: mouse => updateFromMouse(mouse.x)
                        onPositionChanged: mouse => {
                            if (pressed) updateFromMouse(mouse.x)
                        }
                    }
                }

                // -5%, Mute, +5% buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSmall
                        color: minusMouse.containsMouse ? Theme.surface : Theme.bgAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "- 5%"
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                        }

                        MouseArea {
                            id: minusMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: volumeMenu.stepOutput(-5)
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSmall
                        color: volumeMenu.muted ? Theme.accent : (muteMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                        border.width: 1
                        border.color: volumeMenu.muted ? Theme.accent : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: volumeMenu.muted ? "Unmute" : "Mute"
                            color: volumeMenu.muted ? Theme.accentFg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: volumeMenu.muted
                        }

                        MouseArea {
                            id: muteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: volumeMenu.toggleMute()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSmall
                        color: plusMouse.containsMouse ? Theme.surface : Theme.bgAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "+ 5%"
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                        }

                        MouseArea {
                            id: plusMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: volumeMenu.stepOutput(5)
                        }
                    }
                }

                // Output Devices List
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: volumeMenu.outputDevices

                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 32
                            radius: Theme.radiusSmall
                            color: modelData.active ? Theme.accent : (outDevMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                            border.width: 1
                            border.color: modelData.active ? Theme.accent : Theme.border

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    text: modelData.active ? "●" : "○"
                                    color: modelData.active ? Theme.accentFg : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    color: modelData.active ? Theme.accentFg : Theme.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: modelData.active
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: outDevMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: volumeMenu.selectDevice(modelData.id)
                            }
                        }
                    }
                }

                // Divider
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.border
                }

                // Input (Microphone) Header
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "\uf130  INPUT"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: 64
                        implicitHeight: 22
                        radius: Theme.radiusSmall
                        color: volumeMenu.micMuted ? Theme.accent : (micMuteMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                        border.width: 1
                        border.color: volumeMenu.micMuted ? Theme.accent : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: volumeMenu.micMuted ? "Muted" : (volumeMenu.micPercent + "%")
                            color: volumeMenu.micMuted ? Theme.accentFg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: volumeMenu.micMuted
                        }

                        MouseArea {
                            id: micMuteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: volumeMenu.toggleMicMute()
                        }
                    }
                }

                // Input Volume Slider
                Item {
                    id: micSliderTrack
                    Layout.fillWidth: true
                    implicitHeight: 20

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        Rectangle {
                            height: parent.height
                            width: Math.max(0, Math.min(parent.width, parent.width * (Math.min(volumeMenu.micPercent, 100) / 100.0)))
                            radius: 3
                            color: volumeMenu.micMuted ? Theme.fgMuted : Theme.accent
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function updateFromMouse(mx) {
                            const pct = Math.round((mx / micSliderTrack.width) * 100)
                            volumeMenu.setMicPercent(Math.max(0, Math.min(100, pct)))
                        }
                        onPressed: mouse => updateFromMouse(mouse.x)
                        onPositionChanged: mouse => {
                            if (pressed) updateFromMouse(mouse.x)
                        }
                    }
                }

                // Input Devices List
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: volumeMenu.inputDevices

                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 32
                            radius: Theme.radiusSmall
                            color: modelData.active ? Theme.accent : (inDevMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                            border.width: 1
                            border.color: modelData.active ? Theme.accent : Theme.border

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    text: modelData.active ? "●" : "○"
                                    color: modelData.active ? Theme.accentFg : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    color: modelData.active ? Theme.accentFg : Theme.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: modelData.active
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: inDevMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: volumeMenu.selectDevice(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}

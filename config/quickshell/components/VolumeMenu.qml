import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Mpris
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
    property int selectedPlayerIdx: -1

    // Live MPRIS media players (Spotify, Zen/Helium YouTube, Celluloid, etc.)
    readonly property var mediaPlayers: {
        const list = Mpris.players ? Mpris.players.values : []
        const result = []
        for (let i = 0; i < list.length; i++) {
            const p = list[i]
            if (!p) continue
            const hasMeta = (p.trackTitle && p.trackTitle.length > 0) || (p.trackArtist && p.trackArtist.length > 0)
            if (hasMeta || p.isPlaying) {
                result.push(p)
            }
        }
        return result
    }

    readonly property var activePlayer: {
        const list = mediaPlayers
        if (list.length === 0) return null
        if (selectedPlayerIdx >= 0 && selectedPlayerIdx < list.length) {
            return list[selectedPlayerIdx]
        }
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i]
        }
        return list[0]
    }

    readonly property int activePlayerIndex: {
        const p = activePlayer
        if (!p) return -1
        return mediaPlayers.indexOf(p)
    }

    function cycleMediaPlayer() {
        if (mediaPlayers.length <= 1) return
        const cur = activePlayerIndex >= 0 ? activePlayerIndex : 0
        selectedPlayerIdx = (cur + 1) % mediaPlayers.length
    }

    function refreshAll() {
        pollVolProc.running = true
        pollDevicesProc.running = true
    }

    onIsOpenChanged: {
        if (isOpen) {
            selectedPlayerIdx = -1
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
        implicitHeight: Math.min(640, volCol.implicitHeight + 28)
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

                // Now Playing (MPRIS: Spotify, YouTube in browser, Celluloid, etc.)
                ColumnLayout {
                    visible: volumeMenu.activePlayer !== null
                    Layout.fillWidth: true
                    spacing: 8

                    // Divider between Input and Now Playing
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 4
                        implicitHeight: 1
                        color: Theme.border
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "\uf001  NOW PLAYING"
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            readonly property string playerLabel: {
                                const p = volumeMenu.activePlayer
                                if (!p) return ""
                                return p.identity || p.desktopEntry || ""
                            }
                            visible: playerLabel.length > 0
                            text: (volumeMenu.activePlayer && volumeMenu.activePlayer.isPlaying ? "● " : "") + playerLabel
                            color: volumeMenu.activePlayer && volumeMenu.activePlayer.isPlaying ? Theme.accent : Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: volumeMenu.activePlayer ? volumeMenu.activePlayer.isPlaying : false
                            elide: Text.ElideRight
                            Layout.maximumWidth: 140
                        }

                        // Source switcher when 2+ players are active (e.g. Spotify + YouTube)
                        Rectangle {
                            visible: volumeMenu.mediaPlayers.length > 1
                            implicitWidth: playerCycleText.implicitWidth + 10
                            implicitHeight: 18
                            radius: Theme.radiusSmall
                            color: playerCycleMouse.containsMouse ? Theme.surface : Theme.bgAlt
                            border.width: 1
                            border.color: Theme.border

                            Text {
                                id: playerCycleText
                                anchors.centerIn: parent
                                text: (volumeMenu.activePlayerIndex + 1) + "/" + volumeMenu.mediaPlayers.length
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: playerCycleMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: volumeMenu.cycleMediaPlayer()
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: Theme.radiusSmall
                        color: Theme.bgAlt
                        border.width: 1
                        border.color: Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            // Track artwork / video thumbnail (fallback to music icon)
                            Rectangle {
                                implicitWidth: 48
                                implicitHeight: 48
                                radius: Theme.radiusSmall
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.border
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    visible: artImage.status !== Image.Ready
                                    text: "\uf001"
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 16
                                }

                                Image {
                                    id: artImage
                                    anchors.fill: parent
                                    source: volumeMenu.activePlayer && volumeMenu.activePlayer.trackArtUrl ? volumeMenu.activePlayer.trackArtUrl : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                    visible: status === Image.Ready
                                }
                            }

                            // Track / video title + artist/channel
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        const p = volumeMenu.activePlayer
                                        if (!p) return ""
                                        return (p.trackTitle && p.trackTitle.length > 0) ? p.trackTitle : (p.identity || "Playing")
                                    }
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    Layout.fillWidth: true
                                    readonly property string subText: {
                                        const p = volumeMenu.activePlayer
                                        if (!p) return ""
                                        if (p.trackArtist && p.trackArtist.length > 0) return p.trackArtist
                                        if (p.trackAlbum && p.trackAlbum.length > 0) return p.trackAlbum
                                        return p.isPlaying ? "Playing" : "Paused"
                                    }
                                    visible: subText.length > 0
                                    text: subText
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }

                            // Media transport controls (Prev / Play-Pause / Next)
                            RowLayout {
                                spacing: 4

                                Rectangle {
                                    readonly property bool canPrev: volumeMenu.activePlayer ? volumeMenu.activePlayer.canGoPrevious : false
                                    implicitWidth: 26
                                    implicitHeight: 26
                                    radius: Theme.radiusSmall
                                    color: prevMouse.containsMouse && canPrev ? Theme.surface : "transparent"
                                    border.width: prevMouse.containsMouse && canPrev ? 1 : 0
                                    border.color: Theme.border
                                    opacity: canPrev ? 1.0 : 0.35

                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uf048"
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                    }

                                    MouseArea {
                                        id: prevMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: parent.canPrev ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (volumeMenu.activePlayer && volumeMenu.activePlayer.canGoPrevious) {
                                                volumeMenu.activePlayer.previous()
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    readonly property bool canToggle: volumeMenu.activePlayer ? volumeMenu.activePlayer.canTogglePlaying : false
                                    readonly property bool playing: volumeMenu.activePlayer ? volumeMenu.activePlayer.isPlaying : false
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    radius: Theme.radiusSmall
                                    color: playing ? Theme.accent : (playMouse.containsMouse && canToggle ? Theme.surface : Theme.bg)
                                    border.width: 1
                                    border.color: playing ? Theme.accent : Theme.border
                                    opacity: canToggle ? 1.0 : 0.35

                                    Text {
                                        anchors.centerIn: parent
                                        text: parent.playing ? "\uf04c" : "\uf04b"
                                        color: parent.playing ? Theme.accentFg : Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                    }

                                    MouseArea {
                                        id: playMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: parent.canToggle ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (volumeMenu.activePlayer && volumeMenu.activePlayer.canTogglePlaying) {
                                                volumeMenu.activePlayer.togglePlaying()
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    readonly property bool canNext: volumeMenu.activePlayer ? volumeMenu.activePlayer.canGoNext : false
                                    implicitWidth: 26
                                    implicitHeight: 26
                                    radius: Theme.radiusSmall
                                    color: nextMouse.containsMouse && canNext ? Theme.surface : "transparent"
                                    border.width: nextMouse.containsMouse && canNext ? 1 : 0
                                    border.color: Theme.border
                                    opacity: canNext ? 1.0 : 0.35

                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uf051"
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                    }

                                    MouseArea {
                                        id: nextMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: parent.canNext ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (volumeMenu.activePlayer && volumeMenu.activePlayer.canGoNext) {
                                                volumeMenu.activePlayer.next()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

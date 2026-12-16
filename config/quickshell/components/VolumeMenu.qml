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
    property var pendingCmd: []

    onIsOpenChanged: {
        if (isOpen) {
            pollVolProc.running = true
            volKeyTrap.forceActiveFocus()
        }
    }

    Process {
        id: pollVolProc
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: SplitParser {
            onRead: line => {
                volumeMenu.muted = line.indexOf("MUTED") !== -1
                const m = line.match(/([0-9]+\.[0-9]+)/)
                if (m) {
                    volumeMenu.volumePercent = Math.max(0, Math.min(150, Math.round(parseFloat(m[1]) * 100)))
                }
            }
        }
    }

    Process {
        id: volActionProc
        command: volumeMenu.pendingCmd
        onExited: pollVolProc.running = true
    }

    function setPercent(pct) {
        const clamped = Math.max(0, Math.min(150, Math.round(pct)))
        volumePercent = clamped
        pendingCmd = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", clamped + "%"]
        volActionProc.running = true
    }

    function step(delta) {
        setPercent(volumePercent + delta)
    }

    function toggleMute() {
        pendingCmd = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
        volActionProc.running = true
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 320
        implicitHeight: volCol.implicitHeight + 28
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
            Keys.onLeftPressed: volumeMenu.step(-5)
            Keys.onRightPressed: volumeMenu.step(5)
            Keys.onSpacePressed: volumeMenu.toggleMute()
        }

        ColumnLayout {
            id: volCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 14
            }
            spacing: 12

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "\uf028  VOLUME"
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

            // Interactive slider bar (0% - 100%, click or drag)
            Item {
                id: sliderTrack
                Layout.fillWidth: true
                implicitHeight: 24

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
                        volumeMenu.setPercent(Math.max(0, Math.min(100, pct)))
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
                    implicitHeight: 30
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
                        onClicked: volumeMenu.step(-5)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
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
                    implicitHeight: 30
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
                        onClicked: volumeMenu.step(5)
                    }
                }
            }
        }
    }
}

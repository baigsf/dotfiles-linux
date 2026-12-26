import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: powerMenu
    readonly property bool isOpen: ShellState.activeMenu === "power"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:power"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property int selectedIndex: 0
    property var pendingCmd: []

    readonly property var actions: [
        { icon: "⚿", title: "Lock",     subtitle: "Lock Sway session",  cmd: ["swaylock", "-f"] },
        { icon: "☾", title: "Suspend",  subtitle: "Suspend to RAM",     cmd: ["systemctl", "suspend"] },
        { icon: "↪", title: "Logout",   subtitle: "Exit Sway session",  cmd: ["swaymsg", "exit"] },
        { icon: "↻", title: "Reboot",   subtitle: "Restart machine",    cmd: ["systemctl", "reboot"] },
        { icon: "⏻", title: "Shutdown", subtitle: "Power off machine",  cmd: ["systemctl", "poweroff"] }
    ]

    onIsOpenChanged: {
        if (isOpen) {
            selectedIndex = 0
            keyFocusItem.forceActiveFocus()
        }
    }

    Process {
        id: powerProc
        command: powerMenu.pendingCmd
    }

    function runSelected() {
        const action = actions[selectedIndex]
        if (!action) return
        pendingCmd = action.cmd
        ShellState.close()
        powerProc.running = true
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 340
        height: powerContent.implicitHeight + 32
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        Item {
            id: keyFocusItem
            focus: powerMenu.isOpen
            Keys.onEscapePressed: ShellState.close()
            Keys.onReturnPressed: powerMenu.runSelected()
            Keys.onEnterPressed: powerMenu.runSelected()
            Keys.onDownPressed: powerMenu.selectedIndex = (powerMenu.selectedIndex + 1) % powerMenu.actions.length
            Keys.onUpPressed: powerMenu.selectedIndex = (powerMenu.selectedIndex - 1 + powerMenu.actions.length) % powerMenu.actions.length
        }

        ColumnLayout {
            id: powerContent
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            Text {
                text: "⏻  SYSTEM"
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
            }

            Repeater {
                model: powerMenu.actions

                Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: index === powerMenu.selectedIndex

                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: Theme.radiusSmall
                    color: isSelected ? Theme.accent : (pMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                    border.width: 1
                    border.color: isSelected ? Theme.accent : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: modelData.icon
                            color: isSelected ? Theme.accentFg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            Layout.preferredWidth: 18
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.title
                            color: isSelected ? Theme.accentFg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }

                        Text {
                            text: modelData.subtitle
                            color: isSelected ? Theme.accentFg : Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: pMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: powerMenu.selectedIndex = index
                        onClicked: {
                            powerMenu.selectedIndex = index
                            powerMenu.runSelected()
                        }
                    }
                }
            }
        }
    }
}

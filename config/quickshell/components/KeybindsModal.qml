import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: keybindsModal
    readonly property bool isOpen: ShellState.activeMenu === "keybinds"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:keybinds"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var bindings: [
        { key: "Super + Space",       desc: "App Launcher" },
        { key: "Super + Alt + Space", desc: "Main Menu" },
        { key: "Super + Ctrl + T",    desc: "Theme Switcher" },
        { key: "Super + Ctrl + W",    desc: "Wallpaper Picker" },
        { key: "Super + Ctrl + D",    desc: "Default Apps Menu" },
        { key: "Super + Esc",         desc: "System / Power Menu" },
        { key: "Super + L",           desc: "Lock Screen" },
        { key: "Super + Shift + L",   desc: "Logout (Exit Sway)" },
        { key: "Super + I",           desc: "Wi-Fi Menu" },
        { key: "Super + B",           desc: "Bluetooth Menu" },
        { key: "Super + N",           desc: "Notification Center" },
        { key: "Super + K",           desc: "Keybindings Cheatsheet" },
        { key: "Super + Return",      desc: "Default Terminal" },
        { key: "Super + Shift + E",   desc: "Default Text Editor" },
        { key: "Super + Shift + B",   desc: "Default Browser" },
        { key: "Super + Shift + F",   desc: "Default File Manager" },
        { key: "Super + Shift + A",   desc: "Default Coding Agent" },
        { key: "Super + W",           desc: "Close Window (or Minimize to Tray)" },
        { key: "Super + Q",           desc: "Quit Active App" },
        { key: "Super + Shift + Q",   desc: "Force Kill Active App" },
        { key: "Super + F",           desc: "Toggle Fullscreen" },
        { key: "Super + T",           desc: "Toggle Floating" },
        { key: "Super + Arrows",      desc: "Move Focus" },
        { key: "Super + Shift + Arrows", desc: "Move Window" },
        { key: "Super + 1..9, 0",     desc: "Switch Workspace" },
        { key: "Super + Shift + 1..0", desc: "Move Window to Workspace" },
        { key: "Super + - / =",       desc: "Resize Window" },
        { key: "Print / Super+Shift+S", desc: "Screenshot Selection" },
        { key: "Super + Ctrl + S",    desc: "Screenshot Fullscreen" }
    ]

    onIsOpenChanged: {
        if (isOpen) kbKeyTrap.forceActiveFocus()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 520
        height: 490
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        Item {
            id: kbKeyTrap
            focus: keybindsModal.isOpen
            Keys.onEscapePressed: ShellState.close()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "⌨  KEYBINDINGS"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Esc Close"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: keybindsModal.bindings

                delegate: Rectangle {
                    required property var modelData
                    width: parent ? parent.width : 480
                    height: 30
                    radius: Theme.radiusSmall
                    color: Theme.bgAlt

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10

                        Text {
                            text: modelData.key
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            Layout.preferredWidth: 190
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.desc
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}

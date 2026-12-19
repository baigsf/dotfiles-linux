import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: omarchyMenu
    readonly property bool isOpen: ShellState.activeMenu === "omarchy"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:omarchy"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string query: ""
    property int selectedIndex: 0

    readonly property var allItems: [
        { id: "launcher",      icon: "\uf002", title: "Apps",          subtitle: "Launch applications",            shortcut: "Super+Space" },
        { id: "theme",         icon: "\uf1fc", title: "Theme",         subtitle: "Switch color theme (" + Theme.name + ")", shortcut: "Super+Ctrl+T" },
        { id: "wallpaper",     icon: "\uf03e", title: "Wallpaper",     subtitle: "Pick wallpaper from Downloads/Pictures",  shortcut: "Super+Ctrl+W" },
        { id: "defaults",      icon: "\uf013", title: "Defaults",      subtitle: "Terminal, editor, browser, files, agent", shortcut: "Super+Ctrl+D" },
        { id: "wifi",          icon: "\uf1eb", title: "Wi-Fi",         subtitle: "Manage wireless networks",       shortcut: "Super+I" },
        { id: "tailscale",     icon: "\uf0e8", title: "Tailscale",     subtitle: "Toggle VPN & copy peer IPs",     shortcut: "" },
        { id: "bluetooth",     icon: "\uf293", title: "Bluetooth",     subtitle: "Pair & connect devices",         shortcut: "Super+B" },
        { id: "displays",      icon: "\uf108", title: "Displays",      subtitle: "Arrange monitors (wdisplays)",   shortcut: "" },
        { id: "saveDisplays",  icon: "\uf0c7", title: "Save Displays", subtitle: "Persist current monitor layout", shortcut: "" },
        { id: "notifications", icon: "\uf0f3", title: "Notifications", subtitle: "View history & toggle DND",      shortcut: "Super+N" },
        { id: "screenshot",    icon: "\uf030", title: "Screenshot",    subtitle: "Capture selection to clipboard", shortcut: "Super+Shift+S" },
        { id: "keybinds",      icon: "\uf11c", title: "Keybindings",   subtitle: "View Sway & menu shortcuts",     shortcut: "Super+K" },
        { id: "reload",        icon: "\uf021", title: "Reload Sway",   subtitle: "Reload Sway configuration",      shortcut: "Super+Shift+R" },
        { id: "power",         icon: "\uf011", title: "System",        subtitle: "Lock, suspend, reboot, poweroff", shortcut: "Super+Esc" }
    ]

    readonly property var filteredItems: {
        const q = query.trim().toLowerCase()
        if (q.length === 0) return allItems
        return allItems.filter(item =>
            item.title.toLowerCase().indexOf(q) !== -1 ||
            item.subtitle.toLowerCase().indexOf(q) !== -1
        )
    }

    onIsOpenChanged: {
        if (isOpen) {
            query = ""
            selectedIndex = 0
            filterInput.forceActiveFocus()
        }
    }

    onQueryChanged: selectedIndex = 0

    Process {
        id: screenshotProc
        command: ["sh", "-c", "sleep 0.2 && grim -g \"$(slurp)\" - | wl-copy && notify-send -a 'Screenshot' 'Copied selection to clipboard'"]
    }

    Process {
        id: reloadSwayProc
        command: ["swaymsg", "reload"]
    }

    Process {
        id: displaysProc
        command: ["wdisplays"]
    }

    Process {
        id: saveDisplaysProc
        command: [Quickshell.env("HOME") + "/.local/bin/save-displays"]
    }

    function activateSelected() {
        if (filteredItems.length === 0) return
        const idx = Math.max(0, Math.min(selectedIndex, filteredItems.length - 1))
        const item = filteredItems[idx]
        if (!item) return

        if (item.id === "screenshot") {
            ShellState.close()
            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/screenshot", "region", "--delay"])
        } else if (item.id === "reload") {
            ShellState.close()
            reloadSwayProc.running = true
        } else if (item.id === "displays") {
            ShellState.close()
            displaysProc.running = true
        } else if (item.id === "saveDisplays") {
            ShellState.close()
            saveDisplaysProc.running = true
        } else {
            ShellState.open(item.id)
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 520
        height: 540
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Title & Search
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "◈  MENU"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: Theme.name
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: Theme.radiusSmall
                color: Theme.bgAlt
                border.width: 1
                border.color: Theme.accent

                TextInput {
                    id: filterInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentFg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    text: omarchyMenu.query
                    onTextChanged: omarchyMenu.query = text

                    Keys.onEscapePressed: ShellState.close()
                    Keys.onReturnPressed: omarchyMenu.activateSelected()
                    Keys.onEnterPressed: omarchyMenu.activateSelected()
                    Keys.onDownPressed: {
                        if (omarchyMenu.filteredItems.length > 0) {
                            omarchyMenu.selectedIndex = (omarchyMenu.selectedIndex + 1) % omarchyMenu.filteredItems.length
                        }
                    }
                    Keys.onUpPressed: {
                        if (omarchyMenu.filteredItems.length > 0) {
                            omarchyMenu.selectedIndex = (omarchyMenu.selectedIndex - 1 + omarchyMenu.filteredItems.length) % omarchyMenu.filteredItems.length
                        }
                    }

                    Text {
                        visible: filterInput.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Filter menu..."
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }
                }
            }

            ListView {
                id: menuList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: omarchyMenu.filteredItems

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: index === omarchyMenu.selectedIndex

                    width: menuList.width
                    height: 40
                    radius: Theme.radiusSmall
                    color: isSelected ? Theme.accent : (itemMouse.containsMouse ? Theme.surface : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Text {
                            text: modelData.icon
                            color: isSelected ? Theme.accentFg : Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            Layout.preferredWidth: 20
                            Layout.alignment: Qt.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: modelData.title
                                color: isSelected ? Theme.accentFg : Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.subtitle
                                color: isSelected ? Theme.accentFg : Theme.fgMuted
                                opacity: isSelected ? 0.8 : 1.0
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                            horizontalAlignment: Text.AlignRight
                            text: modelData.shortcut
                            color: isSelected ? Theme.accentFg : Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: omarchyMenu.selectedIndex = index
                        onClicked: {
                            omarchyMenu.selectedIndex = index
                            omarchyMenu.activateSelected()
                        }
                    }
                }
            }
        }
    }
}

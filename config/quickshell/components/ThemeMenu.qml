import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: themeMenu
    readonly property bool isOpen: ShellState.activeMenu === "theme"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:theme"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string query: ""
    property int selectedIndex: 0
    property string pendingThemeId: ""

    readonly property var themes: [
        { id: "monochrome",       name: "Monochrome",       swatches: ["#0a0a0a", "#1f1f1f", "#8a8a8a", "#ffffff"] },
        { id: "gruvpink",         name: "GruvPink",         swatches: ["#131313", "#EA90A8", "#b8557d", "#f5f5d0"] },
        { id: "tokyo-night",      name: "Tokyo Night",      swatches: ["#1a1b26", "#7aa2f7", "#bb9af7", "#9ece6a"] },
        { id: "gruvbox",          name: "Gruvbox",          swatches: ["#282828", "#d79921", "#cc241d", "#98971a"] },
        { id: "catppuccin-mocha", name: "Catppuccin Mocha", swatches: ["#1e1e2e", "#cba6f7", "#89b4fa", "#a6e3a1"] },
        { id: "nord",             name: "Nord",             swatches: ["#2e3440", "#88c0d0", "#81a1c1", "#a3be8c"] },
        { id: "rose-pine",        name: "Rosé Pine",        swatches: ["#191724", "#c4a7e7", "#eb6f92", "#f6c177"] },
        { id: "kanagawa",         name: "Kanagawa",         swatches: ["#1f1f28", "#7e9cd8", "#957fb8", "#76946a"] }
    ]

    readonly property var filteredThemes: {
        const q = query.trim().toLowerCase()
        if (q.length === 0) return themes
        return themes.filter(t =>
            t.name.toLowerCase().indexOf(q) !== -1 ||
            t.id.toLowerCase().indexOf(q) !== -1
        )
    }

    onIsOpenChanged: {
        if (isOpen) {
            query = ""
            selectedIndex = 0
            for (let i = 0; i < themes.length; i++) {
                if (themes[i].id === Theme.themeId) {
                    selectedIndex = i
                    break
                }
            }
            themeFilter.forceActiveFocus()
        }
    }

    onQueryChanged: selectedIndex = 0

    Process {
        id: applyThemeProc
        command: [Quickshell.env("HOME") + "/.local/bin/theme-set", themeMenu.pendingThemeId]
    }

    function applySelected() {
        if (filteredThemes.length === 0) return
        const idx = Math.max(0, Math.min(selectedIndex, filteredThemes.length - 1))
        const t = filteredThemes[idx]
        if (!t) return
        pendingThemeId = t.id
        applyThemeProc.running = true
        ShellState.close()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 440
        height: 410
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

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "◐  THEMES"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Active: " + Theme.name
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Theme.radiusSmall
                color: Theme.bgAlt
                border.width: 1
                border.color: Theme.accent

                TextInput {
                    id: themeFilter
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    text: themeMenu.query
                    onTextChanged: themeMenu.query = text

                    Keys.onEscapePressed: ShellState.close()
                    Keys.onReturnPressed: themeMenu.applySelected()
                    Keys.onEnterPressed: themeMenu.applySelected()
                    Keys.onDownPressed: {
                        if (themeMenu.filteredThemes.length > 0) {
                            themeMenu.selectedIndex = (themeMenu.selectedIndex + 1) % themeMenu.filteredThemes.length
                        }
                    }
                    Keys.onUpPressed: {
                        if (themeMenu.filteredThemes.length > 0) {
                            themeMenu.selectedIndex = (themeMenu.selectedIndex - 1 + themeMenu.filteredThemes.length) % themeMenu.filteredThemes.length
                        }
                    }

                    Text {
                        visible: themeFilter.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search theme (e.g. monochrome, gruvbox, tokyo-night)..."
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }
            }

            ListView {
                id: themeList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: themeMenu.filteredThemes

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: index === themeMenu.selectedIndex
                    readonly property bool isActive: modelData.id === Theme.themeId

                    width: themeList.width
                    height: 40
                    radius: Theme.radiusSmall
                    color: isSelected ? Theme.accent : (tMouse.containsMouse ? Theme.surface : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        // Color swatch preview
                        Row {
                            spacing: 4
                            Repeater {
                                model: modelData.swatches
                                Rectangle {
                                    required property string modelData
                                    width: 12
                                    height: 12
                                    radius: 6
                                    color: modelData
                                    border.width: 1
                                    border.color: isSelected ? Theme.accentFg : Theme.border
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.name
                            color: isSelected ? Theme.accentFg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: isSelected || isActive
                        }

                        Text {
                            visible: isActive
                            text: "● active"
                            color: isSelected ? Theme.accentFg : Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: tMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: themeMenu.selectedIndex = index
                        onClicked: {
                            themeMenu.selectedIndex = index
                            themeMenu.applySelected()
                        }
                    }
                }
            }

            Text {
                text: "↑↓ Select   ↵ Apply Theme   Esc Close"
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }
        }
    }
}

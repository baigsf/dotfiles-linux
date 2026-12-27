import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: defaultsMenu
    readonly property bool isOpen: ShellState.activeMenu === "defaults"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:defaults"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string currentTerminal: "alacritty"
    property string currentEditor: "nvim"
    property string currentBrowser: "zen-browser"
    property string currentFileManager: "thunar"
    property string currentAgent: "t3-code"
    property string currentVideo: "celluloid"
    property string currentImage: "imv"
    property string currentPdf: "zen-browser"

    property string activeCategory: "terminal"
    property string customInput: ""
    property var pendingCmd: []

    readonly property string defaultsPath: {
        const cfg = Quickshell.env("XDG_CONFIG_HOME")
        const base = (cfg && cfg.length > 0) ? cfg : (Quickshell.env("HOME") + "/.config")
        return base + "/defaults/defaults.conf"
    }

    readonly property var categories: [
        { key: "terminal",     label: "Terminal",                 presets: ["alacritty", "kitty", "wezterm", "foot"] },
        { key: "editor",       label: "Text Editor",              presets: ["nvim", "vim", "hx", "nano", "code", "zed"] },
        { key: "browser",      label: "Browser",                  presets: ["zen-browser", "brave-origin", "firefox", "chromium", "brave-browser"] },
        { key: "file_manager", label: "File Manager",             presets: ["thunar", "yazi", "ranger", "lf", "nautilus"] },
        { key: "agent",        label: "Coding Agent",             presets: ["t3-code", "claude", "codex", "opencode", "aider"] },
        { key: "video",        label: "Video (mp4, mkv, webm…)",  presets: ["celluloid", "mpv", "vlc"] },
        { key: "image",        label: "Images (png, jpg, webp…)", presets: ["imv", "loupe", "zen-browser", "brave-origin"] },
        { key: "pdf",          label: "PDF Documents",            presets: ["zen-browser", "brave-origin", "firefox", "zathura", "evince", "okular"] }
    ]

    function valueFor(key) {
        if (key === "terminal") return currentTerminal
        if (key === "editor") return currentEditor
        if (key === "browser") return currentBrowser
        if (key === "file_manager") return currentFileManager
        if (key === "agent") return currentAgent
        if (key === "video") return currentVideo
        if (key === "image") return currentImage
        if (key === "pdf") return currentPdf
        return ""
    }

    function parseDefaults(raw) {
        if (!raw) return
        const lines = raw.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim()
            if (line.length === 0 || line.startsWith("#")) continue
            const eq = line.indexOf("=")
            if (eq === -1) continue
            const k = line.slice(0, eq).trim()
            let v = line.slice(eq + 1).trim()
            if ((v.startsWith("\"") && v.endsWith("\"")) || (v.startsWith("'") && v.endsWith("'"))) {
                v = v.slice(1, -1)
            }
            if (k === "TERMINAL") currentTerminal = v
            else if (k === "EDITOR") currentEditor = v
            else if (k === "BROWSER") currentBrowser = v
            else if (k === "FILE_MANAGER") currentFileManager = v
            else if (k === "AGENT") currentAgent = v
            else if (k === "VIDEO_PLAYER") currentVideo = v
            else if (k === "IMAGE_VIEWER") currentImage = v
            else if (k === "PDF_VIEWER") currentPdf = v
        }
    }

    FileView {
        id: defaultsFile
        path: defaultsMenu.defaultsPath
        watchChanges: true
        blockLoading: false
        onLoaded: defaultsMenu.parseDefaults(defaultsFile.text())
        onFileChanged: defaultsFile.reload()
    }

    Process {
        id: setDefaultProc
        command: defaultsMenu.pendingCmd
        onExited: defaultsFile.reload()
    }

    function applyDefault(key, value) {
        const clean = value.trim()
        if (clean.length === 0) return
        pendingCmd = [Quickshell.env("HOME") + "/.local/bin/defaults-set", key, clean]
        setDefaultProc.running = true
        customInput = ""
    }

    onIsOpenChanged: {
        if (isOpen) {
            defaultsFile.reload()
            customInput = ""
            keyTrap.forceActiveFocus()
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

        Item {
            id: keyTrap
            focus: defaultsMenu.isOpen && !customTextInput.activeFocus
            Keys.onEscapePressed: ShellState.close()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "⚙  DEFAULTS"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "~/.config/defaults/defaults.conf"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            // Category rows (scrollable)
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: catListCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: catListCol
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: defaultsMenu.categories

                        Rectangle {
                            required property var modelData
                            readonly property bool selected: defaultsMenu.activeCategory === modelData.key
                            readonly property string curVal: defaultsMenu.valueFor(modelData.key)

                            Layout.fillWidth: true
                            implicitHeight: selected ? (catCol.implicitHeight + 20) : 40
                            radius: Theme.radiusSmall
                            color: selected ? Theme.bgAlt : "transparent"
                            border.width: 1
                            border.color: selected ? Theme.accent : Theme.border

                            ColumnLayout {
                                id: catCol
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    margins: 10
                                }
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: modelData.label
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: curVal
                                        color: Theme.accent
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                }

                                Flow {
                                    visible: selected
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: modelData.presets

                                        Rectangle {
                                            required property string modelData
                                            readonly property bool isCurrent: modelData === curVal
                                            implicitWidth: chipText.implicitWidth + 16
                                            implicitHeight: 26
                                            radius: Theme.radiusSmall
                                            color: isCurrent ? Theme.accent : (cMouse.containsMouse ? Theme.surface : Theme.bg)
                                            border.width: 1
                                            border.color: isCurrent ? Theme.accent : Theme.border

                                            Text {
                                                id: chipText
                                                anchors.centerIn: parent
                                                text: modelData
                                                color: isCurrent ? Theme.accentFg : Theme.fg
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                font.bold: isCurrent
                                            }

                                            MouseArea {
                                                id: cMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: defaultsMenu.applyDefault(defaultsMenu.activeCategory, modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                z: -1
                                cursorShape: Qt.PointingHandCursor
                                onClicked: defaultsMenu.activeCategory = modelData.key
                            }
                        }
                    }
                }
            }

            // Custom command input for active category
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Theme.radiusSmall
                    color: Theme.bgAlt
                    border.width: 1
                    border.color: customTextInput.activeFocus ? Theme.accent : Theme.border

                    TextInput {
                        id: customTextInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        text: defaultsMenu.customInput
                        onTextChanged: defaultsMenu.customInput = text
                        Keys.onEscapePressed: ShellState.close()
                        Keys.onReturnPressed: defaultsMenu.applyDefault(defaultsMenu.activeCategory, text)
                        Keys.onEnterPressed: defaultsMenu.applyDefault(defaultsMenu.activeCategory, text)

                        Text {
                            visible: customTextInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Custom " + defaultsMenu.activeCategory + " command..."
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 64
                    implicitHeight: 34
                    radius: Theme.radiusSmall
                    color: Theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: "Set"
                        color: Theme.accentFg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: defaultsMenu.applyDefault(defaultsMenu.activeCategory, defaultsMenu.customInput)
                    }
                }
            }

            Text {
                text: "Click a category & preset, or type a custom command   ·   Esc Close"
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }
        }
    }
}

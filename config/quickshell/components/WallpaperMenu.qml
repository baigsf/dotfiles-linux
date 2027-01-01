import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: wallMenu
    readonly property bool isOpen: ShellState.activeMenu === "wallpaper"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property var images: []
    property var _scanBuffer: []
    property var pendingCmd: []
    property int selectedIndex: 0
    property double lastNavMs: 0

    onIsOpenChanged: {
        if (isOpen) {
            selectedIndex = 0
            wallGrid.positionViewAtBeginning()
            scanWallpapers()
            wallKeyTrap.forceActiveFocus()
        }
    }

    onSelectedIndexChanged: {
        if (images.length > 0) {
            wallGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
        }
    }

    function gridColumns() {
        return Math.max(1, Math.floor(wallGrid.width / wallGrid.cellWidth))
    }

    function moveSelection(delta, event) {
        if (images.length === 0) return
        const now = Date.now()
        if (event && event.isAutoRepeat && (now - lastNavMs) < 55) {
            event.accepted = true
            return
        }
        lastNavMs = now
        const next = Math.max(0, Math.min(images.length - 1, selectedIndex + delta))
        selectedIndex = next
        if (event) event.accepted = true
    }

    function applySelected() {
        if (images.length === 0) return
        const idx = Math.max(0, Math.min(selectedIndex, images.length - 1))
        applyWallpaper(images[idx].path)
    }

    function scanWallpapers() {
        _scanBuffer = []
        scanProc.running = true
    }

    Process {
        id: scanProc
        command: [
            "sh", "-c",
            "[ -d \"$HOME/wallpapers\" ] && find \"$HOME/wallpapers\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) 2>/dev/null | sort -u"
        ]
        stdout: SplitParser {
            onRead: line => {
                const p = line.trim()
                if (p.length === 0) return
                const parts = p.split("/")
                const name = parts[parts.length - 1]
                const folder = parts.length > 1 ? parts[parts.length - 2] : ""
                wallMenu._scanBuffer.push({ path: p, name: name, folder: folder })
            }
        }
        onExited: {
            wallMenu.images = wallMenu._scanBuffer.slice()
            if (wallMenu.images.length === 0) {
                wallMenu.selectedIndex = 0
            } else if (wallMenu.selectedIndex >= wallMenu.images.length) {
                wallMenu.selectedIndex = wallMenu.images.length - 1
            }
        }
    }

    Process {
        id: setWallProc
        command: wallMenu.pendingCmd
    }

    function applyWallpaper(path) {
        pendingCmd = [Quickshell.env("HOME") + "/.local/bin/wallpaper-set", path]
        setWallProc.running = true
        ShellState.close()
    }

    function clearWallpaper() {
        pendingCmd = [Quickshell.env("HOME") + "/.local/bin/wallpaper-set", "--clear"]
        setWallProc.running = true
        ShellState.close()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 660
        height: 500
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        Item {
            id: wallKeyTrap
            focus: wallMenu.isOpen
            Keys.onEscapePressed: ShellState.close()
            Keys.onReturnPressed: wallMenu.applySelected()
            Keys.onEnterPressed: wallMenu.applySelected()
            Keys.onLeftPressed: (event) => wallMenu.moveSelection(-1, event)
            Keys.onRightPressed: (event) => wallMenu.moveSelection(1, event)
            Keys.onUpPressed: (event) => wallMenu.moveSelection(-wallMenu.gridColumns(), event)
            Keys.onDownPressed: (event) => wallMenu.moveSelection(wallMenu.gridColumns(), event)
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "▣  WALLPAPERS"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }

                Text {
                    text: "(" + wallMenu.images.length + " in ~/wallpapers)"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: 68
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: refMouse.containsMouse ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "Refresh"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }

                    MouseArea {
                        id: refMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wallMenu.scanWallpapers()
                    }
                }

                Rectangle {
                    implicitWidth: 94
                    implicitHeight: 26
                    radius: Theme.radiusSmall
                    color: clrMouse.containsMouse ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "Use Theme BG"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }

                    MouseArea {
                        id: clrMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wallMenu.clearWallpaper()
                    }
                }
            }

            GridView {
                id: wallGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: 204
                cellHeight: 146
                currentIndex: wallMenu.selectedIndex
                model: wallMenu.images

                delegate: Item {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: index === wallMenu.selectedIndex
                    width: wallGrid.cellWidth
                    height: wallGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 5
                        radius: Theme.radiusSmall
                        color: Theme.bgAlt
                        border.width: isSelected ? 2 : 1
                        border.color: (isSelected || cardMouse.containsMouse) ? Theme.accent : Theme.border
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0

                            Image {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                source: "file://" + modelData.path
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 320
                                sourceSize.height: 180
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 26
                                color: isSelected ? Theme.accent : Theme.bgAlt

                                Text {
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 8
                                        rightMargin: 8
                                    }
                                    text: modelData.name
                                    color: isSelected ? Theme.accentFg : Theme.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: isSelected
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: wallMenu.selectedIndex = index
                            onClicked: wallMenu.applyWallpaper(modelData.path)
                        }
                    }
                }

                Text {
                    visible: wallMenu.images.length === 0
                    anchors.centerIn: parent
                    text: "No images found in ~/wallpapers"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Arrows Navigate   ·   Enter Apply   ·   CLI: wallpaper-set <file>"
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

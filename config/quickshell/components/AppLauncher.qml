import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: launcher
    readonly property bool isOpen: ShellState.activeMenu === "launcher"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string query: ""
    property int selectedIndex: 0

    readonly property var hiddenIds: [
        "btop",
        "thunar-bulk-rename",
        "thunar-settings",
        "panel-desktop-handler",
        "panel-preferences"
    ]

    readonly property var filteredApps: {
        const all = DesktopEntries.applications.values
        const q = query.trim().toLowerCase()
        let list = []
        for (let i = 0; i < all.length; i++) {
            const app = all[i]
            if (!app || app.noDisplay) continue
            const appId = (app.id || "").toLowerCase().replace(/\.desktop$/, "")
            if (hiddenIds.indexOf(appId) !== -1) continue
            if (q.length === 0) {
                list.push(app)
            } else {
                const name = (app.name || "").toLowerCase()
                const comment = (app.comment || "").toLowerCase()
                const generic = (app.genericName || "").toLowerCase()
                if (name.indexOf(q) !== -1 || comment.indexOf(q) !== -1 || generic.indexOf(q) !== -1) {
                    list.push(app)
                }
            }
        }
        list.sort((a, b) => (a.name || "").localeCompare(b.name || ""))
        return list
    }

    onIsOpenChanged: {
        if (isOpen) {
            query = ""
            selectedIndex = 0
            searchInput.forceActiveFocus()
        }
    }

    onQueryChanged: selectedIndex = 0

    function launchSelected() {
        if (filteredApps.length === 0) return
        const idx = Math.max(0, Math.min(selectedIndex, filteredApps.length - 1))
        const entry = filteredApps[idx]
        if (entry) {
            entry.execute()
            ShellState.close()
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    Rectangle {
        width: 540
        height: 460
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

            // Header / Search box
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: Theme.radiusSmall
                color: Theme.bgAlt
                border.width: 1
                border.color: Theme.accent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: "›"
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.bold: true
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.fg
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentFg
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        text: launcher.query
                        onTextChanged: launcher.query = text

                        Keys.onEscapePressed: ShellState.close()
                        Keys.onReturnPressed: launcher.launchSelected()
                        Keys.onEnterPressed: launcher.launchSelected()
                        Keys.onDownPressed: {
                            if (launcher.filteredApps.length > 0) {
                                launcher.selectedIndex = (launcher.selectedIndex + 1) % launcher.filteredApps.length
                                appList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain)
                            }
                        }
                        Keys.onUpPressed: {
                            if (launcher.filteredApps.length > 0) {
                                launcher.selectedIndex = (launcher.selectedIndex - 1 + launcher.filteredApps.length) % launcher.filteredApps.length
                                appList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain)
                            }
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Launch application..."
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                    }

                    Text {
                        text: launcher.filteredApps.length + " apps"
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }
            }

            // Application list
            ListView {
                id: appList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: launcher.filteredApps
                currentIndex: launcher.selectedIndex

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: index === launcher.selectedIndex

                    width: appList.width
                    height: 44
                    radius: Theme.radiusSmall
                    color: isSelected ? Theme.accent : (rowMouse.containsMouse ? Theme.surface : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Item {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            Layout.alignment: Qt.AlignVCenter

                            Image {
                                id: appIcon
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                sourceSize.width: 24
                                sourceSize.height: 24
                                source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                                visible: status === Image.Ready
                            }

                            Text {
                                visible: appIcon.status !== Image.Ready
                                anchors.centerIn: parent
                                text: "\uf120"
                                color: isSelected ? Theme.accentFg : Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name || "Unknown"
                                color: isSelected ? Theme.accentFg : Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.bold: isSelected
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: (modelData.comment || "").length > 0
                                text: modelData.comment || ""
                                color: isSelected ? Theme.accentFg : Theme.fgMuted
                                opacity: isSelected ? 0.8 : 1.0
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: launcher.selectedIndex = index
                        onClicked: {
                            launcher.selectedIndex = index
                            launcher.launchSelected()
                        }
                    }
                }
            }

            // Footer hint
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "↑↓ Navigate   ↵ Launch   Esc Close"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Super+Alt+Space: Omarchy Menu"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }
        }
    }
}

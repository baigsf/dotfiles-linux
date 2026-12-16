import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import ".."

Scope {
    id: notifScope

    // Active toast popups (newest on top)
    property var activeToasts: []

    NotificationServer {
        id: server
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        keepOnReload: true

        onNotification: notification => {
            notification.tracked = true
            notifScope.updateCount()

            if (!ShellState.dnd) {
                notifScope.pushToast(notification)
            }
        }
    }

    function updateCount() {
        ShellState.notificationCount = server.trackedNotifications.values.length
    }

    function pushToast(notification) {
        let list = activeToasts.slice()
        list.unshift(notification)
        if (list.length > 4) list = list.slice(0, 4)
        activeToasts = list
        toastTimer.restart()
    }

    function removeToast(notification) {
        activeToasts = activeToasts.filter(n => n !== notification)
    }

    function clearAll() {
        const items = server.trackedNotifications.values.slice()
        for (let i = 0; i < items.length; i++) {
            items[i].dismiss()
        }
        activeToasts = []
        updateCount()
    }

    Timer {
        id: toastTimer
        interval: 5000
        repeat: false
        onTriggered: {
            notifScope.activeToasts = []
        }
    }

    // -------------------------------------------------------------------------
    // 1. Live Toast Popups (Top-Right)
    // -------------------------------------------------------------------------
    PanelWindow {
        id: toastOverlay
        visible: notifScope.activeToasts.length > 0 && ShellState.activeMenu !== "notifications"

        anchors {
            top: true
            right: true
        }
        margins {
            top: 44
            right: 12
        }

        implicitWidth: 340
        implicitHeight: toastColumn.implicitHeight
        color: "transparent"

        WlrLayershell.namespace: "quickshell:notifications-toast"
        WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        ColumnLayout {
            id: toastColumn
            width: parent.width
            spacing: 8

            Repeater {
                model: notifScope.activeToasts

                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: toastContent.implicitHeight + 20
                    radius: Theme.radius
                    color: Theme.bg
                    border.width: 1
                    border.color: Theme.accent

                    ColumnLayout {
                        id: toastContent
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 10
                        }
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: modelData.appName || "Notification"
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                            Text {
                                text: "✕"
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.summary || ""
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            wrapMode: Text.Wrap
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: (modelData.body || "").length > 0
                            text: modelData.body || ""
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: notifScope.removeToast(modelData)
                    }
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // 2. Notification Center Drawer (Super + N or Bar Bell)
    // -------------------------------------------------------------------------
    PanelWindow {
        id: notifDrawer
        readonly property bool isOpen: ShellState.activeMenu === "notifications"

        visible: isOpen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: Qt.rgba(0, 0, 0, 0.4)

        WlrLayershell.namespace: "quickshell:notifications"
        WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        onIsOpenChanged: {
            if (isOpen) {
                notifScope.updateCount()
                drawerKeyTrap.forceActiveFocus()
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.close()
        }

        Rectangle {
            width: 380
            anchors {
                top: parent.top
                bottom: parent.bottom
                right: parent.right
                topMargin: 44
                bottomMargin: 12
                rightMargin: 12
            }
            radius: Theme.radius
            color: Theme.bg
            border.width: 1
            border.color: Theme.border

            MouseArea { anchors.fill: parent }

            Item {
                id: drawerKeyTrap
                focus: notifDrawer.isOpen
                Keys.onEscapePressed: ShellState.close()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "\uf0f3  NOTIFICATIONS"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    // DND toggle
                    Rectangle {
                        implicitWidth: 52
                        implicitHeight: 24
                        radius: Theme.radiusSmall
                        color: ShellState.dnd ? Theme.accent : Theme.bgAlt
                        border.width: 1
                        border.color: ShellState.dnd ? Theme.accent : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "DND"
                            color: ShellState.dnd ? Theme.accentFg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: ShellState.dnd
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.dnd = !ShellState.dnd
                        }
                    }

                    // Clear all
                    Rectangle {
                        implicitWidth: 56
                        implicitHeight: 24
                        radius: Theme.radiusSmall
                        color: Theme.bgAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Clear"
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notifScope.clearAll()
                        }
                    }
                }

                // History list
                ListView {
                    id: historyList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 8
                    model: server.trackedNotifications

                    delegate: Rectangle {
                        required property var modelData
                        width: historyList.width
                        implicitHeight: cardCol.implicitHeight + 20
                        radius: Theme.radiusSmall
                        color: Theme.bgAlt
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            id: cardCol
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                margins: 10
                            }
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.appName || "App"
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                }
                                Text {
                                    text: "✕"
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            modelData.dismiss()
                                            notifScope.updateCount()
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.summary || ""
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                wrapMode: Text.Wrap
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: (modelData.body || "").length > 0
                                text: modelData.body || ""
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    Text {
                        visible: historyList.count === 0
                        anchors.centerIn: parent
                        text: "No notifications"
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}

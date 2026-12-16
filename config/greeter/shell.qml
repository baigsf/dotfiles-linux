import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: greeterRoot

    // Theme colors (defaults to Monochrome; synced from /etc/greetd/theme-colors.json)
    property color bg: "#0a0a0a"
    property color bgAlt: "#141414"
    property color surface: "#1f1f1f"
    property color border: "#333333"
    property color fg: "#f5f5f5"
    property color fgMuted: "#8a8a8a"
    property color accent: "#ffffff"
    property color accentFg: "#0a0a0a"
    property color wallpaper: "#050505"
    property string fontFamily: "JetBrainsMono Nerd Font"

    // Login state
    property string username: ""
    property string password: ""
    property string statusMsg: ""
    property bool isError: false
    property bool submitting: false
    property bool pendingPasswordSubmit: false

    // Read synced theme colors
    FileView {
        id: themeFile
        path: "/etc/greetd/theme-colors.json"
        blockLoading: false
        onLoaded: {
            try {
                const c = JSON.parse(themeFile.text())
                if (c.bg) greeterRoot.bg = c.bg
                if (c.bg_alt) greeterRoot.bgAlt = c.bg_alt
                if (c.surface) greeterRoot.surface = c.surface
                if (c.border) greeterRoot.border = c.border
                if (c.fg) greeterRoot.fg = c.fg
                if (c.fg_muted) greeterRoot.fgMuted = c.fg_muted
                if (c.accent) greeterRoot.accent = c.accent
                if (c.accent_fg) greeterRoot.accentFg = c.accent_fg
                if (c.wallpaper) greeterRoot.wallpaper = c.wallpaper
            } catch (e) {}
        }
    }

    // Read default username written by install.sh
    FileView {
        id: defaultUserFile
        path: "/etc/greetd/default-user"
        blockLoading: false
        onLoaded: {
            const u = defaultUserFile.text().trim()
            if (u.length > 0 && greeterRoot.username.length === 0) {
                greeterRoot.username = u
            }
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Process {
        id: rebootProc
        command: ["systemctl", "reboot"]
    }

    Process {
        id: poweroffProc
        command: ["systemctl", "poweroff"]
    }

    function submitLogin() {
        const user = username.trim()
        if (user.length === 0) {
            isError = true
            statusMsg = "Enter a username"
            return
        }
        if (submitting) return

        isError = false
        statusMsg = "Authenticating..."
        submitting = true

        if (Greetd.state === GreetdState.Inactive) {
            pendingPasswordSubmit = true
            Greetd.createSession(user)
        } else if (Greetd.state === GreetdState.Authenticating) {
            const pw = password
            password = ""
            Greetd.respond(pw)
        } else if (Greetd.state === GreetdState.ReadyToLaunch) {
            greeterRoot.statusMsg = "Starting Sway..."
            Greetd.launch(["sway"])
        } else {
            // Fallback: reset any stuck session and start fresh
            Greetd.cancelSession()
            pendingPasswordSubmit = true
            Greetd.createSession(user)
        }
    }

    Connections {
        target: Greetd

        function onReadyToLaunch() {
            greeterRoot.statusMsg = "Starting Sway..."
            Greetd.launch(["sway"])
        }

        function onStateChanged() {
            if (Greetd.state === GreetdState.ReadyToLaunch) {
                greeterRoot.statusMsg = "Starting Sway..."
                Greetd.launch(["sway"])
            }
        }

        function onLaunched() {
            Qt.quit()
        }

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error) {
                greeterRoot.isError = true
                greeterRoot.statusMsg = message || "Authentication error"
                greeterRoot.submitting = false
                greeterRoot.pendingPasswordSubmit = false
                return
            }

            if (responseRequired && greeterRoot.pendingPasswordSubmit) {
                greeterRoot.pendingPasswordSubmit = false
                const pw = greeterRoot.password
                greeterRoot.password = ""
                Greetd.respond(pw)
            } else if (message && message.length > 0) {
                greeterRoot.statusMsg = message
            }
        }

        function onAuthFailure(message) {
            greeterRoot.isError = true
            greeterRoot.statusMsg = message && message.length > 0 ? message : "Incorrect password"
            greeterRoot.submitting = false
            greeterRoot.pendingPasswordSubmit = false
            greeterRoot.password = ""
        }

        function onError(err) {
            greeterRoot.isError = true
            greeterRoot.statusMsg = err || "Greetd error"
            greeterRoot.submitting = false
            greeterRoot.pendingPasswordSubmit = false
            Greetd.cancelSession()
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property ShellScreen modelData
            screen: modelData

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: greeterRoot.wallpaper

            WlrLayershell.namespace: "quickshell:greeter"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            // Centered Login Card
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 24
                width: 360

                // Clock & Date
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 4

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "h:mm AP")
                        color: greeterRoot.fg
                        font.family: greeterRoot.fontFamily
                        font.pixelSize: 56
                        font.bold: true
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
                        color: greeterRoot.fgMuted
                        font.family: greeterRoot.fontFamily
                        font.pixelSize: 13
                    }
                }

                // Auth Box
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: cardCol.implicitHeight + 36
                    radius: 10
                    color: greeterRoot.bg
                    border.width: 1
                    border.color: greeterRoot.border

                    ColumnLayout {
                        id: cardCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 18
                        }
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "◈  SWAY"
                                color: greeterRoot.fg
                                font.family: greeterRoot.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: Greetd.available ? "ready" : "no socket"
                                color: greeterRoot.fgMuted
                                font.family: greeterRoot.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        // Username field
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 6
                            color: greeterRoot.bgAlt
                            border.width: 1
                            border.color: userInput.activeFocus ? greeterRoot.accent : greeterRoot.border

                            TextInput {
                                id: userInput
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                color: greeterRoot.fg
                                selectionColor: greeterRoot.accent
                                selectedTextColor: greeterRoot.accentFg
                                font.family: greeterRoot.fontFamily
                                font.pixelSize: 13
                                text: greeterRoot.username
                                onTextChanged: greeterRoot.username = text
                                Keys.onTabPressed: passInput.forceActiveFocus()
                                Keys.onReturnPressed: passInput.forceActiveFocus()
                                Keys.onEnterPressed: passInput.forceActiveFocus()

                                Text {
                                    visible: userInput.text.length === 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Username"
                                    color: greeterRoot.fgMuted
                                    font.family: greeterRoot.fontFamily
                                    font.pixelSize: 13
                                }
                            }
                        }

                        // Password field
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 6
                            color: greeterRoot.bgAlt
                            border.width: 1
                            border.color: passInput.activeFocus ? greeterRoot.accent : greeterRoot.border

                            TextInput {
                                id: passInput
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                color: greeterRoot.fg
                                selectionColor: greeterRoot.accent
                                selectedTextColor: greeterRoot.accentFg
                                font.family: greeterRoot.fontFamily
                                font.pixelSize: 13
                                text: greeterRoot.password
                                onTextChanged: greeterRoot.password = text
                                Keys.onTabPressed: userInput.forceActiveFocus()
                                Keys.onReturnPressed: greeterRoot.submitLogin()
                                Keys.onEnterPressed: greeterRoot.submitLogin()

                                Component.onCompleted: passInput.forceActiveFocus()

                                Text {
                                    visible: passInput.text.length === 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Password"
                                    color: greeterRoot.fgMuted
                                    font.family: greeterRoot.fontFamily
                                    font.pixelSize: 13
                                }
                            }
                        }

                        // Login button
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 6
                            color: greeterRoot.accent
                            opacity: greeterRoot.submitting ? 0.7 : 1.0

                            Text {
                                anchors.centerIn: parent
                                text: greeterRoot.submitting ? "Signing in..." : "Sign In"
                                color: greeterRoot.accentFg
                                font.family: greeterRoot.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: greeterRoot.submitLogin()
                            }
                        }

                        // Status / Error message
                        Text {
                            visible: greeterRoot.statusMsg.length > 0
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: greeterRoot.statusMsg
                            color: greeterRoot.isError ? greeterRoot.fg : greeterRoot.fgMuted
                            font.family: greeterRoot.fontFamily
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }

            // Bottom-right power controls
            Row {
                anchors {
                    right: parent.right
                    bottom: parent.bottom
                    margins: 20
                }
                spacing: 8

                Rectangle {
                    implicitWidth: 78
                    implicitHeight: 30
                    radius: 6
                    color: rMouse.containsMouse ? greeterRoot.surface : greeterRoot.bg
                    border.width: 1
                    border.color: greeterRoot.border

                    Text {
                        anchors.centerIn: parent
                        text: "↻ Reboot"
                        color: greeterRoot.fgMuted
                        font.family: greeterRoot.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: rMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rebootProc.running = true
                    }
                }

                Rectangle {
                    implicitWidth: 92
                    implicitHeight: 30
                    radius: 6
                    color: pMouse.containsMouse ? greeterRoot.surface : greeterRoot.bg
                    border.width: 1
                    border.color: greeterRoot.border

                    Text {
                        anchors.centerIn: parent
                        text: "⏻ Poweroff"
                        color: greeterRoot.fgMuted
                        font.family: greeterRoot.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: pMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: poweroffProc.running = true
                    }
                }
            }
        }
    }
}

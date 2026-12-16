import QtQuick
import Quickshell
import Quickshell.Io
import "."
import "components"

ShellRoot {
    id: shellRoot

    // Status bar on every connected monitor
    Variants {
        model: Quickshell.screens

        Bar {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    // Omarchy-style interactive menus & overlays
    AppLauncher {}
    OmarchyMenu {}
    ThemeMenu {}
    DefaultsMenu {}
    WifiMenu {}
    BluetoothMenu {}
    NotificationCenter {}
    PowerMenu {}
    KeybindsModal {}

    // IPC handlers triggered by Sway keybindings (`qs ipc call menu <fn>`)
    IpcHandler {
        target: "menu"

        function toggleLauncher(): void { State.toggle("launcher") }
        function toggleOmarchy(): void { State.toggle("omarchy") }
        function toggleTheme(): void { State.toggle("theme") }
        function toggleDefaults(): void { State.toggle("defaults") }
        function toggleWifi(): void { State.toggle("wifi") }
        function toggleBluetooth(): void { State.toggle("bluetooth") }
        function toggleNotifications(): void { State.toggle("notifications") }
        function togglePower(): void { State.toggle("power") }
        function toggleKeybinds(): void { State.toggle("keybinds") }
        function closeAll(): void { State.close() }
    }

    // IPC handler triggered by `theme-set` for instant palette reload
    IpcHandler {
        target: "theme"

        function reload(): void { Theme.reload() }
    }
}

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
    WallpaperMenu {}
    DefaultsMenu {}
    WifiMenu {}
    TailscaleMenu {}
    BluetoothMenu {}
    VolumeMenu {}
    CalendarMenu {}
    NotificationCenter {}
    PowerMenu {}
    KeybindsModal {}
    FilePicker { id: filePicker }

    // IPC handlers triggered by Sway keybindings (`qs ipc call menu <fn>`)
    IpcHandler {
        target: "menu"

        function toggleLauncher(): void { ShellState.toggle("launcher") }
        function toggleOmarchy(): void { ShellState.toggle("omarchy") }
        function toggleTheme(): void { ShellState.toggle("theme") }
        function toggleWallpaper(): void { ShellState.toggle("wallpaper") }
        function toggleDefaults(): void { ShellState.toggle("defaults") }
        function toggleWifi(): void { ShellState.toggle("wifi") }
        function toggleTailscale(): void { ShellState.toggle("tailscale") }
        function toggleBluetooth(): void { ShellState.toggle("bluetooth") }
        function toggleVolume(): void { ShellState.toggle("volume") }
        function toggleCalendar(): void { ShellState.toggle("calendar") }
        function toggleNotifications(): void { ShellState.toggle("notifications") }
        function togglePower(): void { ShellState.toggle("power") }
        function toggleKeybinds(): void { ShellState.toggle("keybinds") }
        function closeAll(): void { ShellState.close() }
    }

    // IPC handler triggered by `theme-set` for instant palette reload
    IpcHandler {
        target: "theme"

        function reload(): void { Theme.reload() }
    }

    // IPC handler triggered by `qs-file-portal` (XDG Desktop Portal FileChooser)
    IpcHandler {
        target: "filepicker"

        function open(reqFile: string): void { filePicker.openRequest(reqFile) }
        function cancel(reqId: string): void { filePicker.cancelRequest(reqId) }
    }
}

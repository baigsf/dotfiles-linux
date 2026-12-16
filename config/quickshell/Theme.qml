pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Default palette: Monochrome (clean black & white)
    property string name: "Monochrome"
    property string themeId: "monochrome"
    property color bg: "#0a0a0a"
    property color bgAlt: "#141414"
    property color surface: "#1f1f1f"
    property color border: "#333333"
    property color fg: "#f5f5f5"
    property color fgMuted: "#8a8a8a"
    property color accent: "#ffffff"
    property color accentFg: "#0a0a0a"
    property color secondary: "#d4d4d4"
    property color green: "#e5e5e5"
    property color yellow: "#c4c4c4"
    property color red: "#ffffff"
    property color cyan: "#b3b3b3"
    property color wallpaper: "#050505"

    property string fontFamily: "JetBrainsMono Nerd Font"
    property int radius: 8
    property int radiusSmall: 6

    readonly property string activeColorsPath: {
        const cfg = Quickshell.env("XDG_CONFIG_HOME")
        const base = (cfg && cfg.length > 0) ? cfg : (Quickshell.env("HOME") + "/.config")
        return base + "/theme/active-colors.json"
    }

    function applyColors(rawText) {
        if (!rawText || rawText.trim().length === 0) return
        try {
            const c = JSON.parse(rawText)
            if (c.name) root.name = c.name
            if (c.id) root.themeId = c.id
            if (c.bg) root.bg = c.bg
            if (c.bg_alt) root.bgAlt = c.bg_alt
            if (c.surface) root.surface = c.surface
            if (c.border) root.border = c.border
            if (c.fg) root.fg = c.fg
            if (c.fg_muted) root.fgMuted = c.fg_muted
            if (c.accent) root.accent = c.accent
            if (c.accent_fg) root.accentFg = c.accent_fg
            if (c.secondary) root.secondary = c.secondary
            if (c.green) root.green = c.green
            if (c.yellow) root.yellow = c.yellow
            if (c.red) root.red = c.red
            if (c.cyan) root.cyan = c.cyan
            if (c.wallpaper) root.wallpaper = c.wallpaper
        } catch (e) {
            console.warn("Theme: failed to parse colors JSON:", e)
        }
    }

    function reload() {
        colorsFile.reload()
    }

    FileView {
        id: colorsFile
        path: root.activeColorsPath
        watchChanges: true
        blockLoading: false

        onLoaded: root.applyColors(colorsFile.text())
        onFileChanged: colorsFile.reload()
    }
}

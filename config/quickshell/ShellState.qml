pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Active overlay/menu: "", "launcher", "omarchy", "theme", "wifi", "bluetooth", "notifications", "power", "keybinds"
    property string activeMenu: ""
    property bool dnd: false
    property int notificationCount: 0

    function toggle(name) {
        if (root.activeMenu === name) {
            root.activeMenu = ""
        } else {
            root.activeMenu = name
        }
    }

    function open(name) {
        root.activeMenu = name
    }

    function close() {
        root.activeMenu = ""
    }
}

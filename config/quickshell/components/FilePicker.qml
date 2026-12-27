import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

PanelWindow {
    id: picker
    readonly property bool isOpen: ShellState.activeMenu === "filepicker"

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Qt.rgba(0, 0, 0, 0.55)

    WlrLayershell.namespace: "quickshell:filepicker"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string reqId: ""
    property string mode: "open" // "open", "save", "directory", "save_files"
    property string dialogTitle: "Open File"
    property string acceptLabel: "Open"
    property bool allowMultiple: false
    property string responseFile: ""
    property bool responseSent: true

    property string currentDir: Quickshell.env("HOME") + "/Downloads"
    property string filenameText: ""
    property string filterText: ""
    property bool showHidden: false
    property bool creatingFolder: false
    property string newFolderName: ""

    property var entries: []
    property var selectedPaths: []
    property string _reqBuffer: ""
    property string _lsBuffer: ""
    property var _pendingWriteCmd: []
    property var _pendingMkdirCmd: []
    property string _pendingReqPath: ""

    readonly property string homeDir: Quickshell.env("HOME") || "/home"

    readonly property var quickPlaces: [
        { label: "Home",      path: picker.homeDir },
        { label: "Downloads", path: picker.homeDir + "/Downloads" },
        { label: "Pictures",  path: picker.homeDir + "/Pictures" },
        { label: "Documents", path: picker.homeDir + "/Documents" },
        { label: "Desktop",   path: picker.homeDir + "/Desktop" }
    ]

    readonly property var filteredEntries: {
        const q = picker.filterText.trim().toLowerCase()
        if (q.length === 0) return picker.entries
        return picker.entries.filter(e => e.name.toLowerCase().indexOf(q) !== -1)
    }

    function shortPath(p) {
        if (!p) return "~"
        if (p === homeDir) return "~"
        if (p.startsWith(homeDir + "/")) return "~" + p.slice(homeDir.length)
        return p
    }

    function isSelected(path) {
        return picker.selectedPaths.indexOf(path) !== -1
    }

    function openRequest(reqFilePath) {
        if (!picker.responseSent && picker.responseFile.length > 0) {
            writeResponse(true, [])
        }
        picker._pendingReqPath = reqFilePath
        picker._reqBuffer = ""
        readReqProc.running = false
        readReqProc.running = true
    }

    function cancelRequest(id) {
        if (picker.reqId === id && !picker.responseSent) {
            picker.responseSent = true
            if (ShellState.activeMenu === "filepicker") {
                ShellState.close()
            }
        }
    }

    function loadDir(dirPath) {
        picker.currentDir = dirPath
        picker.selectedPaths = []
        picker.filterText = ""
        picker._lsBuffer = ""
        lsProc.running = false
        lsProc.running = true
    }

    function goUp() {
        const p = picker.currentDir
        if (!p || p === "/") return
        const trimmed = p.endsWith("/") ? p.slice(0, -1) : p
        const idx = trimmed.lastIndexOf("/")
        const parent = idx <= 0 ? "/" : trimmed.slice(0, idx)
        loadDir(parent)
    }

    function writeResponse(cancelled, paths) {
        if (picker.responseSent || picker.responseFile.length === 0) return
        picker.responseSent = true
        const payload = JSON.stringify({
            cancelled: cancelled,
            paths: paths
        })
        picker._pendingWriteCmd = [
            "python3", "-c",
            "import os, sys; dst=sys.argv[1]; tmp=dst+'.tmp'; open(tmp,'w',encoding='utf-8').write(sys.argv[2]); os.replace(tmp,dst)",
            picker.responseFile,
            payload
        ]
        writeProc.running = false
        writeProc.running = true
    }

    function cancelDialog() {
        writeResponse(true, [])
        ShellState.close()
    }

    function confirmDialog() {
        if (picker.mode === "save") {
            const name = picker.filenameText.trim()
            if (name.length === 0) return
            const base = picker.currentDir.endsWith("/") ? picker.currentDir.slice(0, -1) : picker.currentDir
            const full = name.startsWith("/") ? name : (base + "/" + name)
            writeResponse(false, [full])
            ShellState.close()
            return
        }

        if (picker.mode === "directory" || picker.mode === "save_files") {
            const chosen = picker.selectedPaths.length > 0 ? picker.selectedPaths : [picker.currentDir]
            writeResponse(false, chosen)
            ShellState.close()
            return
        }

        // Open file mode
        if (picker.selectedPaths.length > 0) {
            writeResponse(false, picker.selectedPaths)
            ShellState.close()
        }
    }

    function createFolder() {
        const name = picker.newFolderName.trim()
        if (name.length === 0 || name.indexOf("/") !== -1) return
        const base = picker.currentDir.endsWith("/") ? picker.currentDir.slice(0, -1) : picker.currentDir
        const full = base + "/" + name
        picker._pendingMkdirCmd = ["mkdir", "-p", full]
        picker.creatingFolder = false
        picker.newFolderName = ""
        mkdirProc.targetDir = full
        mkdirProc.running = false
        mkdirProc.running = true
    }

    onIsOpenChanged: {
        if (!isOpen && !responseSent) {
            writeResponse(true, [])
        }
    }

    Process {
        id: readReqProc
        command: ["cat", picker._pendingReqPath]
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { picker._reqBuffer += chunk }
        }
        onExited: {
            try {
                const req = JSON.parse(picker._reqBuffer)
                picker.reqId = req.id || ""
                picker.mode = req.mode || "open"
                picker.dialogTitle = req.title || "Open File"
                picker.acceptLabel = req.acceptLabel || (picker.mode === "save" ? "Save" : "Open")
                picker.allowMultiple = !!req.multiple
                picker.responseFile = req.responseFile || ""
                picker.filenameText = req.filename || ""
                picker.creatingFolder = false
                picker.newFolderName = ""
                picker.responseSent = false
                picker.loadDir(req.dir || (picker.homeDir + "/Downloads"))
                ShellState.open("filepicker")
                if (picker.mode === "save") {
                    focusTimer.start()
                } else {
                    pickerKeyTrap.forceActiveFocus()
                }
            } catch (e) {
                console.warn("FilePicker: failed to parse request:", e)
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 30
        repeat: false
        onTriggered: {
            if (picker.isOpen && picker.mode === "save") {
                filenameInput.forceActiveFocus()
                filenameInput.selectAll()
            }
        }
    }

    Process {
        id: lsProc
        command: [
            "python3", "-c",
            "import json, os, sys\n" +
            "d = sys.argv[1]; show_hidden = sys.argv[2] == '1'; dirs_only = sys.argv[3] == '1'\n" +
            "def fmt_size(n):\n" +
            "    for u in ('B','K','M','G'):\n" +
            "        if n < 1024 or u == 'G': return f'{n:.0f}{u}' if u=='B' else f'{n:.1f}{u}'\n" +
            "        n /= 1024.0\n" +
            "out = []\n" +
            "try:\n" +
            "    for e in os.scandir(d):\n" +
            "        if not show_hidden and e.name.startswith('.'): continue\n" +
            "        try:\n" +
            "            is_dir = e.is_dir(follow_symlinks=True)\n" +
            "            if dirs_only and not is_dir: continue\n" +
            "            sz = '' if is_dir else fmt_size(e.stat(follow_symlinks=True).st_size)\n" +
            "        except OSError:\n" +
            "            is_dir = False; sz = ''\n" +
            "        out.append({'name': e.name, 'path': e.path, 'isDir': is_dir, 'size': sz})\n" +
            "except OSError:\n" +
            "    pass\n" +
            "out.sort(key=lambda x: (not x['isDir'], x['name'].lower()))\n" +
            "print(json.dumps(out))",
            picker.currentDir,
            picker.showHidden ? "1" : "0",
            (picker.mode === "directory" || picker.mode === "save_files") ? "1" : "0"
        ]
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { picker._lsBuffer += chunk }
        }
        onExited: {
            try {
                picker.entries = JSON.parse(picker._lsBuffer || "[]")
            } catch (e) {
                picker.entries = []
            }
        }
    }

    Process {
        id: writeProc
        command: picker._pendingWriteCmd
    }

    Process {
        id: mkdirProc
        property string targetDir: ""
        command: picker._pendingMkdirCmd
        onExited: {
            if (targetDir.length > 0) {
                picker.loadDir(targetDir)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: picker.cancelDialog()
    }

    Rectangle {
        width: 560
        height: 440
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }

        Item {
            id: pickerKeyTrap
            focus: picker.isOpen && !filenameInput.activeFocus && !filterInput.activeFocus && !newFolderInput.activeFocus
            Keys.onEscapePressed: picker.cancelDialog()
            Keys.onReturnPressed: picker.confirmDialog()
            Keys.onEnterPressed: picker.confirmDialog()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Backspace) {
                    picker.goUp()
                    event.accepted = true
                }
            }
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
                    text: picker.mode === "save" ? "󰆓" : "󰉋"
                    color: Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                }

                Text {
                    text: picker.dialogTitle
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                // New folder button
                Rectangle {
                    implicitWidth: 68
                    implicitHeight: 24
                    radius: Theme.radiusSmall
                    color: picker.creatingFolder ? Theme.surface : (nfMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                    border.width: 1
                    border.color: picker.creatingFolder ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "+ Folder"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }

                    MouseArea {
                        id: nfMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            picker.creatingFolder = !picker.creatingFolder
                            if (picker.creatingFolder) newFolderInput.forceActiveFocus()
                        }
                    }
                }

                // Hidden files toggle
                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 24
                    radius: Theme.radiusSmall
                    color: picker.showHidden ? Theme.accent : (hidMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                    border.width: 1
                    border.color: picker.showHidden ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: ".*"
                        color: picker.showHidden ? Theme.accentFg : Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: picker.showHidden
                    }

                    MouseArea {
                        id: hidMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            picker.showHidden = !picker.showHidden
                            picker.loadDir(picker.currentDir)
                        }
                    }
                }
            }

            // Quick places bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: picker.quickPlaces

                    Rectangle {
                        required property var modelData
                        readonly property bool isHere: picker.currentDir === modelData.path
                        implicitWidth: placeTxt.implicitWidth + 14
                        implicitHeight: 24
                        radius: Theme.radiusSmall
                        color: isHere ? Theme.accent : (pMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                        border.width: 1
                        border.color: isHere ? Theme.accent : Theme.border

                        Text {
                            id: placeTxt
                            anchors.centerIn: parent
                            text: modelData.label
                            color: isHere ? Theme.accentFg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: isHere
                        }

                        MouseArea {
                            id: pMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: picker.loadDir(modelData.path)
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }

            // Path bar + inline filter
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: Theme.radiusSmall
                    color: upMouse.containsMouse ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "↑"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: upMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: picker.goUp()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: Theme.radiusSmall
                    color: Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: 8
                            rightMargin: 8
                        }
                        text: picker.shortPath(picker.currentDir)
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                    }
                }

                Rectangle {
                    implicitWidth: 140
                    implicitHeight: 28
                    radius: Theme.radiusSmall
                    color: Theme.bgAlt
                    border.width: 1
                    border.color: filterInput.activeFocus ? Theme.accent : Theme.border

                    TextInput {
                        id: filterInput
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        text: picker.filterText
                        onTextChanged: picker.filterText = text
                        Keys.onEscapePressed: picker.cancelDialog()

                        Text {
                            visible: filterInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Filter..."
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }
                }
            }

            // Optional inline new-folder bar
            RowLayout {
                visible: picker.creatingFolder
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: Theme.radiusSmall
                    color: Theme.bgAlt
                    border.width: 1
                    border.color: Theme.accent

                    TextInput {
                        id: newFolderInput
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        text: picker.newFolderName
                        onTextChanged: picker.newFolderName = text
                        Keys.onEscapePressed: { picker.creatingFolder = false; picker.newFolderName = "" }
                        Keys.onReturnPressed: picker.createFolder()
                        Keys.onEnterPressed: picker.createFolder()

                        Text {
                            visible: newFolderInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "New folder name..."
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 64
                    implicitHeight: 28
                    radius: Theme.radiusSmall
                    color: Theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: "Create"
                        color: Theme.accentFg
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: picker.createFolder()
                    }
                }
            }

            // Directory & file list
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.radiusSmall
                color: Theme.bgAlt
                border.width: 1
                border.color: Theme.border
                clip: true

                ListView {
                    id: fileList
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 2
                    clip: true
                    model: picker.filteredEntries

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: picker.isSelected(modelData.path)
                        width: fileList.width
                        height: 28
                        radius: Theme.radiusSmall
                        color: selected ? Theme.accent : (rowMouse.containsMouse ? Theme.surface : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: modelData.isDir ? "󰉋" : "󰈔"
                                color: selected ? Theme.accentFg : (modelData.isDir ? Theme.accent : Theme.fgMuted)
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                            }

                            Text {
                                text: modelData.name
                                color: selected ? Theme.accentFg : Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: selected || modelData.isDir
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.isDir ? "dir" : modelData.size
                                color: selected ? Theme.accentFg : Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor

                            onClicked: {
                                if (modelData.isDir) {
                                    if (picker.mode === "directory" || picker.mode === "save_files") {
                                        picker.selectedPaths = [modelData.path]
                                    } else {
                                        picker.loadDir(modelData.path)
                                    }
                                    return
                                }

                                if (picker.mode === "save") {
                                    picker.filenameText = modelData.name
                                    picker.selectedPaths = [modelData.path]
                                } else if (picker.allowMultiple) {
                                    const next = picker.selectedPaths.slice()
                                    const idx = next.indexOf(modelData.path)
                                    if (idx === -1) next.push(modelData.path)
                                    else next.splice(idx, 1)
                                    picker.selectedPaths = next
                                } else {
                                    picker.selectedPaths = [modelData.path]
                                }
                            }

                            onDoubleClicked: {
                                if (modelData.isDir) {
                                    picker.loadDir(modelData.path)
                                } else if (picker.mode === "open") {
                                    picker.selectedPaths = [modelData.path]
                                    picker.confirmDialog()
                                } else if (picker.mode === "save") {
                                    picker.filenameText = modelData.name
                                    picker.confirmDialog()
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: picker.filteredEntries.length === 0
                    anchors.centerIn: parent
                    text: picker.filterText.length > 0 ? "No matching items" : "Empty folder"
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            // Bottom action bar (filename input for Save, selection status for Open)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    visible: picker.mode === "save"
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: Theme.radiusSmall
                    color: Theme.bgAlt
                    border.width: 1
                    border.color: filenameInput.activeFocus ? Theme.accent : Theme.border

                    TextInput {
                        id: filenameInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        text: picker.filenameText
                        onTextChanged: picker.filenameText = text
                        Keys.onEscapePressed: picker.cancelDialog()
                        Keys.onReturnPressed: picker.confirmDialog()
                        Keys.onEnterPressed: picker.confirmDialog()

                        Text {
                            visible: filenameInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Filename..."
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }
                }

                Text {
                    visible: picker.mode !== "save"
                    Layout.fillWidth: true
                    text: {
                        if (picker.mode === "directory" || picker.mode === "save_files") {
                            return picker.selectedPaths.length > 0
                                ? picker.shortPath(picker.selectedPaths[0])
                                : picker.shortPath(picker.currentDir)
                        }
                        if (picker.selectedPaths.length === 0) return "Select a file   ·   Esc Cancel"
                        if (picker.selectedPaths.length === 1) {
                            const p = picker.selectedPaths[0]
                            return p.slice(p.lastIndexOf("/") + 1)
                        }
                        return picker.selectedPaths.length + " files selected"
                    }
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideMiddle
                }

                Rectangle {
                    implicitWidth: 68
                    implicitHeight: 32
                    radius: Theme.radiusSmall
                    color: cancelMouse.containsMouse ? Theme.surface : Theme.bgAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "Cancel"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: cancelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: picker.cancelDialog()
                    }
                }

                Rectangle {
                    readonly property bool canConfirm: {
                        if (picker.mode === "save") return picker.filenameText.trim().length > 0
                        if (picker.mode === "directory" || picker.mode === "save_files") return true
                        return picker.selectedPaths.length > 0
                    }
                    implicitWidth: Math.max(72, okTxt.implicitWidth + 24)
                    implicitHeight: 32
                    radius: Theme.radiusSmall
                    color: canConfirm ? Theme.accent : Theme.surface
                    opacity: canConfirm ? 1.0 : 0.55

                    Text {
                        id: okTxt
                        anchors.centerIn: parent
                        text: picker.acceptLabel
                        color: canConfirm ? Theme.accentFg : Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: canConfirm ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (canConfirm) picker.confirmDialog()
                        }
                    }
                }
            }
        }
    }
}

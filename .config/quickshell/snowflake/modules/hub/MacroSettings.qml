import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../services"

Flickable {
    id: page

    required property var hub
    property bool active: false

    property var macros: ({})
    property bool loaded: false
    property bool broken: false
    property string profile: "_default"
    property int slot: 0
    property var windowClasses: []
    property var layouts: []

    property string draftIcon: ""
    property string draftType: "none"
    property var draftMods: []
    property string draftKey: ""
    property string draftCommand: ""
    property string draftClass: ""
    property bool dirty: false
    property bool capturing: false
    property string message: ""

    readonly property string filePath: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/snowflake/macrobar/macros.json"
    readonly property var icons: [0xF018F, 0xF0192, 0xF0190, 0xF054C, 0xF044E, 0xF0193, 0xF0349, 0xF018D, 0xF059F, 0xF024B, 0xF040A, 0xF03E4, 0xF057E, 0xF0100, 0xF033E, 0xF0450, 0xF0156, 0xF0415, 0xF0174, 0xF075A, 0xF0361, 0xF01EE, 0xF04CE, 0xF0493].map(c => String.fromCodePoint(c))
    readonly property var profiles: ["_default"].concat(Object.keys(page.macros).filter(k => k.charAt(0) !== "_").sort())
    readonly property var suggestions: page.windowClasses.filter(c => page.profiles.indexOf(c) < 0).slice(0, 10)

    readonly property var scanKeys: ({
        16: "Q", 17: "W", 18: "E", 19: "R", 20: "T", 21: "Y", 22: "U", 23: "I", 24: "O", 25: "P",
        30: "A", 31: "S", 32: "D", 33: "F", 34: "G", 35: "H", 36: "J", 37: "K", 38: "L",
        44: "Z", 45: "X", 46: "C", 47: "V", 48: "B", 49: "N", 50: "M",
        2: "1", 3: "2", 4: "3", 5: "4", 6: "5", 7: "6", 8: "7", 9: "8", 10: "9", 11: "0",
        15: "Tab", 41: "grave", 57: "space", 28: "Return", 1: "Escape",
        103: "Up", 105: "Left", 106: "Right", 108: "Down",
        59: "F1", 60: "F2", 61: "F3", 62: "F4", 63: "F5", 64: "F6", 65: "F7", 66: "F8", 67: "F9", 68: "F10", 87: "F11", 88: "F12"
    })

    contentWidth: width
    contentHeight: column.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    onActiveChanged: {
        page.capturing = false
        if (!page.active)
            return
        page.message = ""
        file.reload()
        clientsProc.running = true
        layoutProc.running = true
        page.loadDraft()
    }

    function entryAt(name, index) {
        const set = page.macros[name]
        return Array.isArray(set) && set[index] ? set[index] : null
    }

    function quote(arg) {
        return /^[A-Za-z0-9_\-.\/:=@%+,]+$/.test(arg) ? arg : "'" + String(arg).replace(/'/g, "'\\''") + "'"
    }

    function commandText(args) {
        if (args.length === 3 && (args[0] === "sh" || args[0] === "bash") && (args[1] === "-c" || args[1] === "-lc"))
            return args[2]
        return args.map(a => page.quote(a)).join(" ")
    }

    function loadDraft() {
        const entry = page.entryAt(page.profile, page.slot)
        page.capturing = false
        page.draftIcon = entry ? (entry.icon || "") : ""
        page.draftType = "none"
        page.draftMods = []
        page.draftKey = ""
        page.draftCommand = ""
        page.draftClass = page.profile === "_default" ? "" : page.profile
        if (entry && entry.exec && entry.exec.length > 0) {
            page.draftType = "command"
            page.draftCommand = page.commandText(entry.exec)
        } else if (entry && entry.launch && entry.launch.length > 1) {
            page.draftType = "launch"
            page.draftClass = entry.launch[0]
            page.draftCommand = page.commandText(entry.launch.slice(1))
        } else if (entry && entry.keys) {
            const comma = entry.keys.indexOf(",")
            page.draftType = "keys"
            page.draftMods = entry.keys.slice(0, comma).split(" ").filter(m => m !== "")
            page.draftKey = entry.keys.slice(comma + 1).trim()
        }
        iconField.text = page.draftIcon
        commandField.text = page.draftCommand
        classField.text = page.draftClass
        page.dirty = false
    }

    function edit() {
        page.dirty = true
        page.message = ""
    }

    function toggleMod(mod) {
        const order = ["SUPER", "CTRL", "ALT", "SHIFT"]
        const has = page.draftMods.indexOf(mod) >= 0
        page.draftMods = order.filter(m => m === mod ? !has : page.draftMods.indexOf(m) >= 0)
        page.edit()
    }

    function capture(event) {
        if ([Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_AltGr].indexOf(event.key) >= 0)
            return
        const name = page.scanKeys[event.nativeScanCode - 8]
        if (!name) {
            page.message = I18n.tr("Эта клавиша не поддерживается")
            return
        }
        const mods = []
        if (event.modifiers & Qt.MetaModifier) mods.push("SUPER")
        if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
        if (event.modifiers & Qt.AltModifier) mods.push("ALT")
        if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT")
        page.draftMods = mods
        page.draftKey = name
        page.capturing = false
        page.edit()
    }

    function write(next) {
        page.macros = next
        file.setText(JSON.stringify(next, null, 2) + "\n")
    }

    function copyOf() {
        return JSON.parse(JSON.stringify(page.macros))
    }

    function store(entry) {
        const next = page.copyOf()
        const set = Array.isArray(next[page.profile]) ? next[page.profile] : []
        while (set.length < 4)
            set.push(null)
        set[page.slot] = entry
        next[page.profile] = set
        page.write(next)
    }

    function save() {
        if (page.broken || !page.loaded)
            return
        if (page.draftType === "none") {
            page.store(null)
        } else {
            const entry = { icon: page.draftIcon }
            if (page.draftType === "keys") {
                if (page.draftKey === "") {
                    page.message = I18n.tr("Сначала запишите клавишу")
                    return
                }
                entry.keys = page.draftMods.join(" ") + "," + page.draftKey
            } else {
                const command = page.draftCommand.trim()
                const cls = page.draftClass.trim()
                if (command === "" || (page.draftType === "launch" && cls === "")) {
                    page.message = I18n.tr("Заполните все поля")
                    return
                }
                const old = page.entryAt(page.profile, page.slot)
                const oldArgs = old ? (page.draftType === "command" ? old.exec : old.launch && old.launch.slice(1)) : null
                const args = oldArgs && oldArgs.length > 0 && page.commandText(oldArgs) === command ? oldArgs : ["sh", "-c", command]
                if (page.draftType === "command")
                    entry.exec = args
                else
                    entry.launch = [cls].concat(args)
            }
            page.store(entry)
        }
        page.loadDraft()
        page.message = I18n.tr("Сохранено")
    }

    function addProfile(name) {
        const cls = name.trim().toLowerCase()
        if (cls === "" || cls.charAt(0) === "_" || page.broken || !page.loaded)
            return
        if (page.profiles.indexOf(cls) < 0) {
            const next = page.copyOf()
            next[cls] = [null, null, null, null]
            page.write(next)
        }
        page.profile = cls
        newClass.text = ""
        page.loadDraft()
    }

    property bool removeArmed: false

    function removeProfile() {
        if (!page.removeArmed) {
            page.removeArmed = true
            disarm.restart()
            return
        }
        page.removeArmed = false
        const next = page.copyOf()
        delete next[page.profile]
        if (next["_layouts"])
            delete next["_layouts"][page.profile]
        page.profile = "_default"
        page.write(next)
        page.loadDraft()
    }

    function layoutOf(name) {
        const map = page.macros["_layouts"]
        return map && typeof map[name] === "number" ? map[name] : -1
    }

    function setLayout(index) {
        if (page.broken || !page.loaded)
            return
        const next = page.copyOf()
        const map = next["_layouts"] || {}
        if (index < 0)
            delete map[page.profile]
        else
            map[page.profile] = index
        next["_layouts"] = map
        page.write(next)
    }

    Timer {
        id: disarm
        interval: 3000
        onTriggered: page.removeArmed = false
    }

    FileView {
        id: file
        path: page.filePath
        printErrors: false

        onLoaded: {
            try {
                page.macros = JSON.parse(file.text())
                page.broken = false
                backupProc.running = true
            } catch (e) {
                page.macros = ({})
                page.broken = true
            }
            page.loaded = true
            if (!page.dirty)
                page.loadDraft()
        }

        onLoadFailed: {
            page.macros = ({})
            page.broken = false
            page.loaded = true
        }
    }

    Process {
        id: backupProc
        command: ["sh", "-c", "[ -e \"$1.bak\" ] || cp \"$1\" \"$1.bak\"", "sh", page.filePath]
    }

    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const names = JSON.parse(this.text).map(c => String(c["class"] || "").toLowerCase()).filter(c => c !== "")
                    page.windowClasses = Array.from(new Set(names)).sort()
                } catch (e) {
                    page.windowClasses = []
                }
            }
        }
    }

    Process {
        id: layoutProc
        command: ["hyprctl", "getoption", "input:kb_layout", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    page.layouts = String(JSON.parse(this.text).str || "").split(",").map(s => s.trim()).filter(s => s !== "")
                } catch (e) {
                    page.layouts = []
                }
            }
        }
    }

    component Card: Rectangle {
        id: card
        property string title: ""
        default property alias content: body.data

        Layout.fillWidth: true
        implicitHeight: body.implicitHeight + 24
        radius: 8
        color: "transparent"
        border.width: 1
        border.color: page.hub.bgTrack

        ColumnLayout {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: card.title
                color: page.hub.textDim
                font.pixelSize: 12
                font.bold: true
            }
        }
    }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property string glyph: ""
        property bool current: false
        property color hoverFill: page.hub.accentSecondary
        signal clicked

        implicitWidth: Math.max(34, chipRow.implicitWidth + 24)
        implicitHeight: 34
        radius: 6
        color: chip.current ? page.hub.accentPrimary : chipArea.containsMouse ? chip.hoverFill : page.hub.bgTrack
        scale: chipArea.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6

            Text {
                visible: chip.glyph !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: chip.glyph
                font.family: page.hub.iconFont
                font.pixelSize: 16
                color: chip.current ? page.hub.bgPanel : page.hub.textMain
            }

            Text {
                visible: chip.label !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: chip.label
                font.pixelSize: 13
                font.bold: chip.current
                color: chip.current ? page.hub.bgPanel : page.hub.textMain
            }
        }

        MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    component Hint: Text {
        Layout.fillWidth: true
        color: page.hub.textDim
        font.pixelSize: 11
        wrapMode: Text.WordWrap
    }

    ColumnLayout {
        id: column
        width: page.width
        spacing: 10

        Text {
            text: I18n.tr("Макропанель")
            color: page.hub.textMain
            font.pixelSize: 20
            font.bold: true
        }

        Hint {
            visible: page.broken
            color: page.hub.danger
            text: I18n.tr("Файл macros.json повреждён, изменения не сохраняются")
        }

        Card {
            title: I18n.tr("Приложение")

            Flow {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: page.profiles

                    Chip {
                        required property string modelData
                        label: modelData === "_default" ? I18n.tr("По умолчанию") : modelData
                        current: page.profile === modelData
                        onClicked: {
                            page.profile = modelData
                            page.removeArmed = false
                            page.message = ""
                            page.loadDraft()
                        }
                    }
                }
            }

            Hint {
                visible: page.suggestions.length > 0
                text: I18n.tr("Добавить из открытых окон")
            }

            Flow {
                Layout.fillWidth: true
                visible: page.suggestions.length > 0
                spacing: 8

                Repeater {
                    model: page.suggestions

                    Chip {
                        required property string modelData
                        label: "+ " + modelData
                        onClicked: page.addProfile(modelData)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                HubInput {
                    id: newClass
                    hub: page.hub
                    Layout.fillWidth: true
                    implicitHeight: 34
                    placeholder: I18n.tr("Класс окна, например firefox-esr")
                    onAccepted: page.addProfile(newClass.text)
                }

                Chip {
                    label: I18n.tr("Добавить")
                    onClicked: page.addProfile(newClass.text)
                }

                Chip {
                    visible: page.profile !== "_default"
                    label: page.removeArmed ? I18n.tr("Точно удалить?") : I18n.tr("Удалить")
                    hoverFill: page.hub.danger
                    onClicked: page.removeProfile()
                }
            }
        }

        Card {
            title: I18n.tr("Кнопка")

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: 4

                    Chip {
                        required property int index
                        readonly property var entry: page.entryAt(page.profile, index)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 40
                        glyph: entry ? (entry.icon || "") : ""
                        label: "F" + (index + 9)
                        current: page.slot === index
                        opacity: entry || current ? 1 : 0.55
                        onClicked: {
                            page.slot = index
                            page.message = ""
                            page.loadDraft()
                        }
                    }
                }
            }
        }

        Card {
            title: I18n.tr("Действие")

            Flow {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: [
                        { id: "none", name: "Нет" },
                        { id: "keys", name: "Клавиши" },
                        { id: "command", name: "Команда" },
                        { id: "launch", name: "Открыть программу" }
                    ]

                    Chip {
                        required property var modelData
                        label: I18n.tr(modelData.name)
                        current: page.draftType === modelData.id
                        onClicked: {
                            page.draftType = modelData.id
                            page.capturing = false
                            page.edit()
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: page.draftType === "keys"
                spacing: 8

                Rectangle {
                    id: recorder
                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: 6
                    color: page.hub.bgTrack
                    border.width: 1
                    border.color: page.capturing ? page.hub.accentPrimary : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: page.capturing ? I18n.tr("Нажмите комбинацию…")
                            : page.draftKey !== "" ? page.draftMods.concat([page.draftKey]).join(" + ")
                            : I18n.tr("Записать комбинацию")
                        color: page.capturing ? page.hub.accentPrimary : page.hub.textMain
                        font.pixelSize: 14
                        font.bold: true
                    }

                    Keys.onPressed: function(event) {
                        if (!page.capturing)
                            return
                        event.accepted = true
                        page.capture(event)
                    }

                    onActiveFocusChanged: if (!activeFocus) page.capturing = false

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            page.capturing = true
                            page.message = ""
                            recorder.forceActiveFocus()
                        }
                    }
                }

                RowLayout {
                    spacing: 8

                    Repeater {
                        model: ["SUPER", "CTRL", "ALT", "SHIFT"]

                        Chip {
                            required property string modelData
                            label: modelData
                            current: page.draftMods.indexOf(modelData) >= 0
                            onClicked: page.toggleMod(modelData)
                        }
                    }
                }
            }

            HubInput {
                id: classField
                hub: page.hub
                Layout.fillWidth: true
                implicitHeight: 34
                visible: page.draftType === "launch"
                placeholder: I18n.tr("Класс окна, например firefox-esr")
                onTextChanged: if (text !== page.draftClass) { page.draftClass = text; page.edit() }
            }

            HubInput {
                id: commandField
                hub: page.hub
                Layout.fillWidth: true
                implicitHeight: 34
                visible: page.draftType === "command" || page.draftType === "launch"
                placeholder: page.draftType === "launch" ? I18n.tr("Команда запуска, например firefox") : I18n.tr("Команда, например playerctl play-pause")
                onTextChanged: if (text !== page.draftCommand) { page.draftCommand = text; page.edit() }
                onAccepted: page.save()
            }

            Hint {
                visible: page.draftType !== "none"
                text: I18n.tr("Значок")
            }

            Flow {
                Layout.fillWidth: true
                visible: page.draftType !== "none"
                spacing: 6

                Repeater {
                    model: page.icons

                    Chip {
                        required property string modelData
                        glyph: modelData
                        implicitWidth: 34
                        current: page.draftIcon === modelData
                        onClicked: iconField.text = modelData
                    }
                }

                HubInput {
                    id: iconField
                    hub: page.hub
                    implicitWidth: 74
                    implicitHeight: 34
                    centered: true
                    placeholder: I18n.tr("свой")
                    maximumLength: 4
                    onTextChanged: if (text !== page.draftIcon) { page.draftIcon = text; page.edit() }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 12

                HubButton {
                    hub: page.hub
                    text: I18n.tr("Сохранить")
                    active: page.dirty && !page.broken
                    onClicked: page.save()
                }

                Text {
                    Layout.fillWidth: true
                    text: page.message !== "" ? page.message : page.dirty ? I18n.tr("Есть несохранённые изменения") : ""
                    color: page.message === I18n.tr("Сохранено") ? page.hub.accentPrimary : page.hub.textDim
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
            }
        }

        Card {
            visible: page.profile !== "_default" && page.layouts.length > 1
            title: I18n.tr("Раскладка при запуске программы")

            Flow {
                Layout.fillWidth: true
                spacing: 8

                Chip {
                    label: I18n.tr("Не менять")
                    current: page.layoutOf(page.profile) < 0
                    onClicked: page.setLayout(-1)
                }

                Repeater {
                    model: page.layouts

                    Chip {
                        required property string modelData
                        required property int index
                        label: modelData.toUpperCase()
                        current: page.layoutOf(page.profile) === index
                        onClicked: page.setLayout(index)
                    }
                }
            }
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "translations.js" as Translations

Singleton {
    id: root

    readonly property var languages: [
        { id: "ru", name: "Русский" },
        { id: "en", name: "English" },
        { id: "pl", name: "Polski" },
        { id: "uk", name: "Українська" },
        { id: "da", name: "Dansk" }
    ]

    property string lang: "ru"

    readonly property string owmLang: root.lang === "uk" ? "ua" : root.lang

    function known(id) {
        return root.languages.some(l => l.id === id)
    }

    function tr(text) {
        const index = ["en", "pl", "uk", "da"].indexOf(root.lang)
        if (index < 0)
            return text.replace(/\|s$/, "")
        const entry = Translations.table[text]
        return entry ? entry[index] : text
    }

    function presetName(name) {
        const prefix = "Польз. "
        return name.indexOf(prefix) === 0 ? root.tr(prefix) + name.slice(prefix.length) : root.tr(name)
    }

    function windows(n) {
        const one = n % 10 === 1 && n % 100 !== 11
        const few = n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14)
        if (root.lang === "en")
            return n === 1 ? "window" : "windows"
        if (root.lang === "pl")
            return n === 1 ? "okno" : (few ? "okna" : "okien")
        if (root.lang === "uk")
            return one ? "вікно" : (few ? "вікна" : "вікон")
        if (root.lang === "da")
            return n === 1 ? "vindue" : "vinduer"
        return one ? "окно" : (few ? "окна" : "окон")
    }

    function setLang(id) {
        if (!root.known(id) || id === root.lang)
            return
        root.lang = id
        root.save()
    }

    readonly property string filePath: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/snowflake/hub/lang"

    function save() {
        if (writer.running)
            return
        writer.payload = root.lang
        writer.running = true
    }

    FileView {
        id: file
        path: root.filePath
        watchChanges: true
        printErrors: false
        onLoaded: {
            const id = file.text().trim()
            if (root.known(id))
                root.lang = id
        }
        onFileChanged: file.reload()
    }

    Process {
        id: writer

        property string payload: ""

        command: ["sh", "-c",
            "f=\"$1\"; mkdir -p \"$(dirname \"$f\")\" && printf '%s' \"$2\" > \"$f.tmp\" && mv -f \"$f.tmp\" \"$f\"",
            "sh", root.filePath, writer.payload]

        onExited: {
            if (writer.payload !== root.lang)
                Qt.callLater(root.save)
        }
    }
}

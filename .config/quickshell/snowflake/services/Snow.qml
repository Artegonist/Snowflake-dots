pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool enabled: false
    property string mode: "snow"
    property bool sound: true
    property real volume: 1

    readonly property var modes: ["snow", "rain", "leaves", "sakura"]
    readonly property string state: (root.enabled ? "1" : "0") + " " + root.mode + " " + (root.sound ? "1" : "0") + " " + root.volume.toFixed(2)

    function setEnabled(value) {
        if (value === root.enabled)
            return
        root.enabled = value
        root.save()
    }

    function setMode(value) {
        if (value === root.mode || root.modes.indexOf(value) < 0)
            return
        root.mode = value
        root.save()
    }

    function setSound(value) {
        if (value === root.sound)
            return
        root.sound = value
        root.save()
    }

    function setVolume(value) {
        const next = Math.max(0, Math.min(2, value))
        if (next === root.volume)
            return
        root.volume = next
        root.save()
    }

    function load(text) {
        const parts = text.trim().split(" ")
        root.enabled = parts[0] === "1"
        root.mode = root.modes.indexOf(parts[1]) < 0 ? "snow" : parts[1]
        root.sound = parts[2] !== "0"
        const volume = parseFloat(parts[3])
        root.volume = isNaN(volume) ? 1 : Math.max(0, Math.min(2, volume))
    }

    readonly property string filePath: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/snowflake/hub/snow"

    function save() {
        if (writer.running)
            return
        writer.payload = root.state
        writer.running = true
    }

    FileView {
        id: file
        path: root.filePath
        watchChanges: true
        printErrors: false
        onLoaded: root.load(file.text())
        onFileChanged: file.reload()
    }

    Process {
        id: writer

        property string payload: ""

        command: ["sh", "-c",
            "f=\"$1\"; mkdir -p \"$(dirname \"$f\")\" && printf '%s' \"$2\" > \"$f.tmp\" && mv -f \"$f.tmp\" \"$f\"",
            "sh", root.filePath, writer.payload]

        onExited: {
            if (writer.payload !== root.state)
                Qt.callLater(root.save)
        }
    }
}

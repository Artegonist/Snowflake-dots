import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property string mode: ""
    property real volume: 1

    property string current: ""
    property bool ready: false
    property bool stopping: false

    readonly property string folder: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/snowflake/modules/snow/sounds/"
    readonly property string wanted: root.mode === "" || root.volume <= 0 ? "" : root.mode + " " + root.volume.toFixed(2)

    function sync() {
        if (!root.ready)
            return
        if (player.running) {
            if (root.current !== root.wanted && !root.stopping) {
                root.stopping = true
                player.running = false
            }
            return
        }
        if (root.wanted === "" || retry.running)
            return
        root.current = root.wanted
        player.running = true
    }

    onWantedChanged: {
        retry.stop()
        root.sync()
    }

    Process {
        running: true
        command: ["pkill", "-f", "(ffmpeg|paplay).*modules/snow/sounds/"]

        onExited: {
            root.ready = true
            root.sync()
        }
    }

    Timer {
        id: retry
        interval: 3000
        onTriggered: root.sync()
    }

    Process {
        id: player

        command: ["setpriv", "--pdeathsig", "KILL", "--",
            "ffmpeg", "-nostdin", "-v", "quiet", "-stream_loop", "-1",
            "-i", root.folder + root.current.split(" ")[0] + ".ogg",
            "-af", "volume=" + root.current.split(" ")[1],
            "-f", "pulse", "snowflake-weather"]

        onExited: {
            if (!root.stopping)
                retry.restart()
            root.stopping = false
            root.current = ""
            Qt.callLater(root.sync)
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "../../services"
import "zones.js" as Zones

Scope {
    id: root

    property var panels: []
    property var desktop: ({})
    property string lastOutput: ""

    readonly property bool hidden: Quickshell.screens.every(screen => root.desktop[screen.name] !== undefined && root.desktop[screen.name].covered)

    WeatherSound {
        mode: Snow.enabled && Snow.sound && !root.hidden ? Snow.mode : ""
        volume: Snow.volume
    }

    function refresh() {
        if (Snow.enabled && !query.running)
            query.running = true
    }

    function apply(output) {
        if (output === root.lastOutput)
            return
        const parts = output.split(/\n\s*\n\s*\n/).filter(part => part.trim() !== "")
        if (parts.length < 3)
            return
        let monitors, clients, layers
        try {
            monitors = JSON.parse(parts[0])
            clients = JSON.parse(parts[1])
            layers = JSON.parse(parts[2])
        } catch (error) {
            return
        }
        const next = {}
        for (const monitor of monitors)
            next[monitor.name] = Zones.windowZones(monitor, clients, layers)
        root.lastOutput = output
        root.desktop = next
    }

    Process {
        id: query

        command: ["hyprctl", "--batch", "j/monitors;j/clients;j/layers"]

        stdout: StdioCollector {
            onStreamFinished: root.apply(this.text)
        }
    }

    Timer {
        interval: 200
        running: Snow.enabled
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Connections {
        target: Hyprland
        enabled: Snow.enabled

        function onRawEvent(event) {
            root.refresh()
        }
    }

    Variants {
        model: Snow.enabled ? Quickshell.screens : []

        PanelWindow {
            id: win

            required property var modelData

            readonly property var info: root.desktop[win.modelData.name]

            readonly property var zones: {
                if (!win.info)
                    return [{ x: 0, y: 0, w: win.width, h: win.height, snow: false }]
                if (win.info.covered)
                    return win.info.zones
                const open = root.panels
                    .filter(panel => Zones.panelOpen(panel) && panel.screen && panel.screen.name === win.modelData.name)
                    .map(panel => Zones.panelZone(panel, win.width, win.height, win.info.reserved, ExclusionMode.Ignore))
                return open.concat(win.info.zones)
            }

            screen: win.modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "snowflake-snow"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            SnowField {
                anchors.fill: parent
                zones: win.zones
                mode: Snow.mode
            }
        }
    }
}

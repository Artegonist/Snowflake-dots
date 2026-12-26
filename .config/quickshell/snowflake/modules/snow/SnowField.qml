import QtQuick
import "zones.js" as Zones

Item {
    id: field

    property var zones: []
    property string mode: "snow"

    readonly property var settings: ({
        snow: { area: 14000, max: 220, slow: 22000, fast: 9000 },
        rain: { area: 9000, max: 260, slow: 1300, fast: 750 },
        leaves: { area: 45000, max: 60, slow: 18000, fast: 9000 },
        sakura: { area: 26000, max: 100, slow: 20000, fast: 10000 }
    })

    readonly property var preset: field.settings[field.mode] || field.settings.snow
    readonly property int count: Math.min(field.preset.max, Math.round(field.width * field.height / field.preset.area))

    onModeChanged: {
        loader.active = false
        loader.active = true
    }

    Loader {
        id: loader
        anchors.fill: parent
        sourceComponent: particles
    }

    Component {
        id: particles

        Item {
            Repeater {
                model: field.count

                delegate: Item {
                    id: drop

                    readonly property string kind: field.mode
                    readonly property bool rain: drop.kind === "rain"
                    readonly property bool sprite: drop.kind === "leaves" || drop.kind === "sakura"
                    readonly property real depth: Math.random()
                    readonly property real column: Math.random()
                    readonly property real offset: Math.random()
                    readonly property real drift: drop.rain ? 0 : drop.sprite ? 30 + Math.random() * 90 : 10 + Math.random() * 35
                    readonly property real turn: Math.random() * Math.PI * 2
                    readonly property real spin: (Math.random() < 0.5 ? -1 : 1) * (180 + Math.random() * 540)
                    readonly property int variant: Math.floor(Math.random() * (drop.kind === "leaves" ? 4 : 3))
                    property real progress: 0
                    readonly property real phase: (drop.progress + drop.offset) % 1
                    readonly property real slant: drop.rain ? drop.phase * field.height * 0.12 : 0

                    width: drop.rain ? 1 + drop.depth
                         : drop.kind === "leaves" ? 14 + drop.depth * 18
                         : drop.kind === "sakura" ? 9 + drop.depth * 10
                         : 2 + drop.depth * 4
                    height: drop.rain ? 12 + drop.depth * 18 : drop.width
                    x: drop.column * field.width * (drop.rain ? 1.12 : 1) - drop.slant + Math.sin(drop.turn + drop.phase * Math.PI * 4) * drop.drift
                    y: drop.phase * (field.height + drop.height * 2) - drop.height
                    visible: Zones.fits(field.zones, drop.x, drop.y, drop.width, drop.height, field.width, field.height)

                    Rectangle {
                        anchors.fill: parent
                        visible: !drop.sprite
                        radius: width / 2
                        rotation: drop.rain ? 7 : 0
                        antialiasing: true
                        color: drop.rain ? "#a9c8ee" : "white"
                        opacity: drop.rain ? 0.3 + drop.depth * 0.4 : 0.35 + drop.depth * 0.55
                    }

                    Image {
                        anchors.fill: parent
                        visible: drop.sprite
                        source: drop.sprite ? Qt.resolvedUrl("sprites/" + (drop.kind === "leaves" ? "leaf" : "petal") + drop.variant + ".png") : ""
                        mipmap: true
                        opacity: 0.6 + drop.depth * 0.35
                        rotation: drop.turn * 57 + drop.phase * drop.spin

                        transform: Scale {
                            origin.x: drop.width / 2
                            xScale: 0.35 + 0.65 * Math.abs(Math.cos(drop.turn + drop.phase * Math.PI * 6))
                        }
                    }

                    NumberAnimation on progress {
                        from: 0
                        to: 1
                        duration: field.preset.slow - drop.depth * (field.preset.slow - field.preset.fast)
                        loops: Animation.Infinite
                    }
                }
            }
        }
    }
}

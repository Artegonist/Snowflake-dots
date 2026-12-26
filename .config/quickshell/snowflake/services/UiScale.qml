pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // ------------------------- CONSTANTS -------------------------
    readonly property real refWidth: 1920
    readonly property real refHeight: 1080
    readonly property real gamma: 0.85
    readonly property real autoMin: 0.65
    readonly property real autoMax: 2.0
    readonly property real manualMin: 0.5
    readonly property real manualMax: 2.0
    readonly property real step: 0.05
    readonly property real absoluteMin: 0.4
    readonly property real edgeMargin: 16
    readonly property real topReserve: 40

    readonly property var panelList: [
        { id: "hub",       title: I18n.tr("Хаб") },
        { id: "audio",     title: I18n.tr("Звук") },
        { id: "player",    title: I18n.tr("Плеер") },
        { id: "wifi",      title: I18n.tr("Вай-Фай") },
        { id: "bluetooth", title: I18n.tr("Блютуз") },
        { id: "battery",   title: I18n.tr("Батарея") },
        { id: "sysinfo",   title: I18n.tr("Система") },
        { id: "clipboard", title: I18n.tr("Буфер обмена") },
        { id: "pet",       title: I18n.tr("Питомец") },
        { id: "macro",     title: I18n.tr("Макросы") },
        { id: "power",     title: I18n.tr("Меню питания") },
        { id: "osd",       title: I18n.tr("ОСД") }
    ]

    // ------------------------- STATE -------------------------
    property real userScale: 0
    property var panels: ({})

    readonly property real qtFactor: {
        const v = parseFloat(Quickshell.env("QT_SCALE_FACTOR") || "")
        return v > 0 ? v : 1
    }

    // ------------------------- MATH -------------------------
    function clamp(v, lo, hi) {
        return Math.max(lo, Math.min(hi, v))
    }

    function logicalSize(screen) {
        const s = screen ? screen : (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
        if (!s || !(s.width > 0) || !(s.height > 0))
            return { w: root.refWidth, h: root.refHeight }
        return { w: s.width * root.qtFactor, h: s.height * root.qtFactor }
    }

    function autoScale(screen) {
        const sz = root.logicalSize(screen)
        const k = Math.min(sz.w / root.refWidth, sz.h / root.refHeight)
        return root.clamp(Math.pow(k, root.gamma), root.autoMin, root.autoMax)
    }

    function panelMultiplier(key) {
        const v = root.panels ? root.panels[key] : undefined
        return (typeof v === "number" && v > 0) ? root.clamp(v, root.manualMin, root.manualMax) : 1
    }

    function scaleFor(key, screen, baseW, baseH) {
        const sz = root.logicalSize(screen)
        const wanted = (root.userScale > 0 ? root.userScale : root.autoScale(screen)) * root.panelMultiplier(key)
        const fit = Math.min((sz.w - 2 * root.edgeMargin) / baseW, (sz.h - root.topReserve) / baseH)
        const s = Math.max(root.absoluteMin, Math.min(wanted, fit))
        return Math.round(s * 100) / 100 / root.qtFactor
    }

    function baseScale(screen) {
        return root.userScale > 0 ? root.userScale : root.autoScale(screen)
    }

    // ------------------------- SETTERS -------------------------
    function setUserScale(value) {
        root.userScale = value > 0 ? root.clamp(Math.round(value * 100) / 100, root.manualMin, root.manualMax) : 0
        root.save()
    }

    function setPanelScale(key, value) {
        const next = Object.assign({}, root.panels)
        if (value > 0 && Math.abs(value - 1) > 0.001)
            next[key] = root.clamp(Math.round(value * 100) / 100, root.manualMin, root.manualMax)
        else
            delete next[key]
        root.panels = next
        root.save()
    }

    function resetAll() {
        root.userScale = 0
        root.panels = ({})
        root.save()
    }

    // ------------------------- STORAGE -------------------------
    readonly property string filePath: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/snowflake/hub/ui.json"

    function apply(raw) {
        let data = null
        try {
            data = JSON.parse(raw)
        } catch (e) {
            data = null
        }
        if (!data || typeof data !== "object")
            return

        const s = (typeof data.scale === "number" && data.scale > 0)
            ? root.clamp(data.scale, root.manualMin, root.manualMax) : 0
        if (Math.abs(s - root.userScale) > 0.0001)
            root.userScale = s

        const next = {}
        const src = (data.panels && typeof data.panels === "object") ? data.panels : {}
        for (const key in src) {
            const v = src[key]
            if (typeof v === "number" && v > 0)
                next[key] = root.clamp(v, root.manualMin, root.manualMax)
        }
        if (JSON.stringify(next) !== JSON.stringify(root.panels))
            root.panels = next
    }

    function save() {
        const payload = JSON.stringify({ scale: root.userScale, panels: root.panels })
        if (writer.running) {
            root.pendingPayload = payload
            root.hasPending = true
            return
        }
        writer.payload = payload
        writer.running = true
    }

    property string pendingPayload: ""
    property bool hasPending: false

    FileView {
        id: file
        path: root.filePath
        watchChanges: true
        printErrors: false
        onLoaded: root.apply(file.text())
        onFileChanged: file.reload()
    }

    Process {
        id: writer

        property string payload: ""

        command: ["sh", "-c",
            "f=\"$1\"; mkdir -p \"$(dirname \"$f\")\" && printf '%s' \"$2\" > \"$f.tmp\" && mv -f \"$f.tmp\" \"$f\"",
            "sh", root.filePath, writer.payload]

        onExited: {
            if (!root.hasPending)
                return
            root.hasPending = false
            writer.payload = root.pendingPayload
            Qt.callLater(function() { writer.running = true })
        }
    }
}

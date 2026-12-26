pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool enabled: false
    property bool restart: false
    property string status: ""
    property string gesture: ""

    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/snowflake/gestures"
    readonly property string script: Quickshell.shellPath("modules/gesture/gestures.py")

    readonly property string label: {
        if (status === "setup") return I18n.tr("Сначала запусти setup.sh")
        if (status === "nocamera") return I18n.tr("Камера не найдена")
        if (status === "error") return I18n.tr("Ошибка жестов")
        if (status === "locked") return I18n.tr("Пауза")
        if (status === "starting") return I18n.tr("Запуск камеры…")
        if (gesture === "volume_up") return I18n.tr("Громче")
        if (gesture === "volume_down") return I18n.tr("Тише")
        if (gesture === "mute") return I18n.tr("Звук вкл/выкл")
        if (gesture === "play_pause") return I18n.tr("Пауза / играть")
        if (gesture === "cursor") return I18n.tr("Курсор")
        if (gesture === "click_left") return I18n.tr("Левый клик")
        if (gesture === "click_right") return I18n.tr("Правый клик")
        if (gesture === "drag") return I18n.tr("Перетаскивание")
        if (gesture === "hub") return I18n.tr("Хаб")
        if (gesture === "next_workspace") return I18n.tr("Следующий стол")
        if (gesture === "prev_workspace") return I18n.tr("Предыдущий стол")
        return I18n.tr("Камера включена")
    }

    function setEnabled(value) {
        if (value === enabled) return
        enabled = value
        gesture = ""
        status = value ? "starting" : ""
        if (!value) {
            restart = false
            process.running = false
        } else if (process.running) {
            restart = true
        } else {
            process.running = true
        }
    }

    function toggle() { setEnabled(!enabled) }

    Process {
        id: process

        command: ["sh", "-c",
            "[ -x \"$1/venv/bin/python\" ] && [ -s \"$1/model.task\" ] || exit 3; exec \"$1/venv/bin/python\" \"$2\" \"$1/model.task\" 2>\"$1/log.txt\"",
            "sh", root.dataDir, root.script]

        stdout: SplitParser {
            onRead: line => {
                let data
                try { data = JSON.parse(line) } catch (e) { return }
                if (!root.enabled) return
                if (data.status) root.status = data.status
                if (data.gesture) {
                    root.gesture = data.gesture
                    clear.restart()
                }
            }
        }

        onExited: (code, exitStatus) => {
            if (!root.enabled) return
            if (root.restart) {
                root.restart = false
                Qt.callLater(() => process.running = true)
                return
            }
            root.enabled = false
            root.status = code === 3 ? "setup" : (code === 4 ? "nocamera" : "error")
            fail.restart()
        }
    }

    Timer {
        id: clear
        interval: 1400
        onTriggered: root.gesture = ""
    }

    Timer {
        id: fail
        interval: 5000
        onTriggered: if (!root.enabled) root.status = ""
    }
}

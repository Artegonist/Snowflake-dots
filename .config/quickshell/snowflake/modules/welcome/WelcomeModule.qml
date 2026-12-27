import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../services"
import "../hub"

Scope {
    id: root

    property bool shown: false
    property bool windowVisible: false
    property int page: 0
    property string targetScreen: ""

    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "Symbols Nerd Font"

    readonly property string stateDir:
        (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/snowflake"
    readonly property string flagPath: stateDir + "/welcome-done"

    readonly property var pageTitles: [
        I18n.tr("Добро пожаловать"),
        I18n.tr("Приложения и система"),
        I18n.tr("Окна и рабочие столы"),
        I18n.tr("Панели и хаб"),
        I18n.tr("Всё готово")
    ]
    readonly property int lastPage: pageTitles.length - 1

    readonly property var appsColumns: [
        [
            { title: I18n.tr("Приложения"), rows: [
                { k: ["Super", "Q"], d: I18n.tr("Терминал") },
                { k: ["Super", "W"], d: I18n.tr("Лаунчер (ещё раз — закрыть)") },
                { k: ["Super", "E"], d: I18n.tr("Файловый менеджер") },
                { k: ["Super", "R"], d: I18n.tr("Браузер") },
                { k: ["Super", "V"], d: I18n.tr("История буфера обмена") },
                { k: ["Super", "M"], d: I18n.tr("Панель макросов") },
                { k: ["Super", "G"], d: I18n.tr("Жесты камерой вкл/выкл") }
            ] },
            { title: I18n.tr("Скриншоты"), rows: [
                { k: ["XF86Cut"], d: I18n.tr("Экран (+Super — окно, +Shift — область)") }
            ] }
        ],
        [
            { title: I18n.tr("Система"), rows: [
                { k: ["Super", "N"], d: I18n.tr("Следующие обои") },
                { k: ["Super", "K"], d: I18n.tr("Следующий режим тайлинга") },
                { k: ["Super", "P"], d: I18n.tr("Перезапустить Waybar") },
                { k: ["Super", "Ctrl", "R"], d: I18n.tr("Перезагрузить конфиг Hyprland") },
                { k: ["Alt", "Shift"], d: I18n.tr("Сменить язык (us / ru / dk)") },
                { k: ["Super", "F1"], d: I18n.tr("Открыть это окно снова") }
            ] }
        ]
    ]

    readonly property var windowColumns: [
        [
            { title: I18n.tr("Окна"), rows: [
                { k: ["Super", "C"], d: I18n.tr("Закрыть окно") },
                { k: ["Super", "D"], d: I18n.tr("Плавающее окно (800×600)") },
                { k: ["Super", "U"], d: I18n.tr("Режим плавающих окон вкл/выкл") },
                { k: ["Super", "A"], d: I18n.tr("Развернуть на весь экран") },
                { k: ["Super", "Shift", "A"], d: I18n.tr("Полноэкранный режим") },
                { k: ["Super", "F"], d: I18n.tr("Сменить направление разделения") },
                { k: ["Super", "Shift", "F"], d: I18n.tr("Зафиксировать разделение") },
                { k: ["Super", "S"], d: I18n.tr("Поменять окна местами") },
                { k: ["Super", "Tab"], d: I18n.tr("Следующее окно (+Shift — прошлое)") }
            ] }
        ],
        [
            { title: I18n.tr("Фокус и перемещение"), rows: [
                { k: ["Super", "← ↑ → ↓"], d: I18n.tr("Переключить фокус") },
                { k: ["Super", "Shift", "← ↑ → ↓"], d: I18n.tr("Переместить окно") },
                { k: ["Super", "Ctrl", "← ↑ → ↓"], d: I18n.tr("Изменить размер") },
                { k: ["Super", "Alt", "← ↑ → ↓"], d: I18n.tr("Сдвинуть плавающее окно") }
            ] },
            { title: I18n.tr("Рабочие столы и мышь"), rows: [
                { k: ["Super", "1 … 5"], d: I18n.tr("Перейти на рабочий стол") },
                { k: ["Super", "Shift", "1 … 5"], d: I18n.tr("Перенести окно на стол") },
                { k: ["Super", I18n.tr("ЛКМ")], d: I18n.tr("Перетаскивать окно") },
                { k: ["Super", I18n.tr("ПКМ")], d: I18n.tr("Менять размер окна") },
                { k: [I18n.tr("3 пальца ← →")], d: I18n.tr("Переключить стол жестом") }
            ] }
        ]
    ]

    readonly property var panelCards: [
        { icon: "\uf017", title: I18n.tr("Хаб"), hint: I18n.tr("клик по часам"), desc: I18n.tr("Темы, обои, календарь, погода, таймер, настройки") },
        { icon: "\uf028", title: I18n.tr("Звук"), hint: I18n.tr("иконка громкости"), desc: I18n.tr("Громкость и устройства, эквалайзер. Колесо мыши — громкость") },
        { icon: "\uf001", title: I18n.tr("Плеер"), hint: I18n.tr("ПКМ по кнопкам плеера"), desc: I18n.tr("Управление музыкой и тексты песен") },
        { icon: "\uf1eb", title: "Wi-Fi", hint: I18n.tr("иконка сети"), desc: I18n.tr("Список сетей и подключение") },
        { icon: "\uf293", title: "Bluetooth", hint: I18n.tr("иконка Bluetooth"), desc: I18n.tr("Устройства и сопряжение") },
        { icon: "\uf240", title: I18n.tr("Батарея"), hint: I18n.tr("иконка батареи"), desc: I18n.tr("Заряд и режим питания") },
        { icon: "\uf2db", title: I18n.tr("Система"), hint: I18n.tr("CPU / память / температура"), desc: I18n.tr("Подробная информация о системе") },
        { icon: "\uf011", title: I18n.tr("Питание"), hint: I18n.tr("кнопка питания"), desc: I18n.tr("Выключить, перезагрузить, выйти, заблокировать. Держи кнопку 1.5 с") },
        { icon: "\uf0ea", title: I18n.tr("Буфер обмена"), hint: "Super + V", desc: I18n.tr("История копирования, текст и картинки") },
        { icon: "\uf11c", title: I18n.tr("Макросы"), hint: "Super + M", desc: I18n.tr("Быстрые действия для текущего приложения") },
        { icon: "\uf1b0", title: I18n.tr("Питомец"), hint: I18n.tr("значок в верхней панели"), desc: I18n.tr("Живёт на рабочем столе") },
        { icon: "\uf2dc", title: I18n.tr("Эффекты"), hint: I18n.tr("настройки в хабе"), desc: I18n.tr("Снег, дождь, листья и сакура со звуком") }
    ]

    function show() {
        const m = Hyprland.focusedMonitor
        targetScreen = m ? m.name : (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
        page = 0
        hideTimer.stop()
        windowVisible = true
        shown = true
    }

    function hide() {
        if (!shown) return
        shown = false
        hideTimer.restart()
        markDone.running = true
    }

    function toggle() { if (shown) hide(); else show() }
    function next() { if (page < lastPage) page++; else hide() }
    function prev() { if (page > 0) page-- }

    Timer {
        id: hideTimer
        interval: 820
        onTriggered: root.windowVisible = false
    }

    Process {
        id: checkFlag
        command: ["test", "-f", root.flagPath]
        running: true
        onExited: (code, status) => { if (code !== 0) startDelay.start() }
    }

    Timer {
        id: startDelay
        interval: 1500
        onTriggered: root.show()
    }

    Process {
        id: markDone
        command: ["sh", "-c", "mkdir -p \"$1\" && touch \"$2\"", "sh", root.stateDir, root.flagPath]
    }

    IpcHandler {
        target: "welcome"

        function toggle(): void { root.toggle() }
        function show(): void { root.show() }
        function hide(): void { root.hide() }
        function next(): void { root.next() }
        function prev(): void { root.prev() }
        function reset(): void { resetFlag.running = true }
    }

    Process {
        id: resetFlag
        command: ["rm", "-f", root.flagPath]
    }

    component RevealFx: Item {
        id: fx
        property Item target: parent
        property bool play: false
        property int delay: 0
        property real fromX: 0
        property real fromY: 26
        property int duration: 560

        visible: false
        width: 0
        height: 0

        Translate { id: tr; x: fx.fromX; y: fx.fromY }

        function reset() {
            anim.stop()
            if (target) target.opacity = 0
            tr.x = fromX
            tr.y = fromY
        }

        function replay() {
            reset()
            anim.restart()
        }

        onPlayChanged: { if (play) replay(); else reset() }

        Component.onCompleted: {
            if (target) target.transform = [tr]
            reset()
            if (play) anim.restart()
        }

        SequentialAnimation {
            id: anim
            PauseAnimation { duration: fx.delay }
            ParallelAnimation {
                NumberAnimation {
                    target: fx.target
                    property: "opacity"
                    to: 1
                    duration: fx.duration * 0.8
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: tr
                    property: "x"
                    to: 0
                    duration: fx.duration
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: tr
                    property: "y"
                    to: 0
                    duration: fx.duration
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.4
                }
            }
        }
    }

    component PageSlot: Item {
        id: slot
        property int idx: 0
        property int current: 0
        readonly property bool isCurrent: idx === current

        opacity: isCurrent ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

        transform: Translate {
            x: slot.isCurrent ? 0 : (slot.idx < slot.current ? -140 : 140)
            Behavior on x { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }
        }
    }

    component KeyCap: Rectangle {
        id: cap
        property string label: ""

        implicitWidth: Math.max(34, capText.implicitWidth + 20)
        implicitHeight: 34
        radius: 6
        color: Theme.bgTrack
        border.width: 1
        border.color: Theme.accentSecondary

        Text {
            id: capText
            anchors.centerIn: parent
            text: cap.label
            color: Theme.textMain
            font.family: root.monoFont
            font.pixelSize: 15
            font.bold: true
        }
    }

    component HotkeyRow: RowLayout {
        id: hr
        property var keys: []
        property string desc: ""
        property bool active: false
        property int order: 0

        spacing: 18

        RevealFx {
            play: hr.active
            delay: 120 + hr.order * 55
            fromX: -46
            fromY: 0
        }

        Row {
            Layout.preferredWidth: 280
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            Repeater {
                model: hr.keys
                delegate: Row {
                    id: keyItem
                    required property int index
                    required property string modelData
                    spacing: 6

                    KeyCap {
                        label: keyItem.modelData
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        visible: keyItem.index < hr.keys.length - 1
                        text: "+"
                        color: Theme.textDim
                        font.pixelSize: 15
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: hr.desc
            color: Theme.textMain
            font.pixelSize: 18
            wrapMode: Text.WordWrap
        }
    }

    component HotkeyColumns: RowLayout {
        id: hc
        property var columns: []
        property bool active: false
        spacing: 56

        Repeater {
            model: hc.columns
            delegate: ColumnLayout {
                id: colDel
                required property int index
                required property var modelData
                readonly property int ci: index

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                spacing: 26

                Repeater {
                    model: colDel.modelData
                    delegate: ColumnLayout {
                        id: secDel
                        required property int index
                        required property var modelData
                        readonly property int si: index

                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            id: secTitle
                            text: secDel.modelData.title.toUpperCase()
                            color: Theme.accentPrimary
                            font.pixelSize: 15
                            font.bold: true
                            font.letterSpacing: 1.6

                            RevealFx {
                                play: hc.active
                                delay: 60 + secDel.si * 120 + colDel.ci * 40
                                fromX: -30
                                fromY: 0
                            }
                        }

                        Repeater {
                            model: secDel.modelData.rows
                            delegate: HotkeyRow {
                                required property int index
                                required property var modelData
                                Layout.fillWidth: true
                                keys: modelData.k
                                desc: modelData.d
                                active: hc.active
                                order: index + secDel.si * 4 + colDel.ci
                            }
                        }
                    }
                }
            }
        }
    }

    component NavButton: Rectangle {
        id: nb
        property string text: ""
        property bool primary: false
        signal clicked()

        implicitWidth: navLabel.implicitWidth + 44
        implicitHeight: 44
        radius: 6
        border.width: 1
        border.color: Theme.accentSecondary
        color: primary
               ? (navMouse.containsMouse ? Theme.accentSecondary : Theme.accentPrimary)
               : (navMouse.containsMouse ? Theme.bgTrack : "transparent")

        Behavior on color { ColorAnimation { duration: 140 } }

        Text {
            id: navLabel
            anchors.centerIn: parent
            text: nb.text
            color: nb.primary ? Theme.bgPanelBattery : Theme.textMain
            font.pixelSize: 17
            font.bold: true
        }

        MouseArea {
            id: navMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: nb.clicked()
        }
    }

    component PanelCard: Rectangle {
        id: pc
        property var info: ({})
        property bool active: false
        property int order: 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        radius: 6
        color: Theme.bgTrack

        RevealFx {
            play: pc.active
            delay: 150 + pc.order * 70
            fromX: 0
            fromY: 46
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 18

            Rectangle {
                id: iconBox
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 56
                Layout.preferredHeight: 56
                radius: 6
                color: Theme.accentPrimary

                Text {
                    anchors.centerIn: parent
                    text: pc.info.icon || ""
                    color: Theme.bgPanelBattery
                    font.family: root.iconFont
                    font.pixelSize: 26
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 4

                Text {
                    text: pc.info.title || ""
                    color: Theme.textMain
                    font.pixelSize: 20
                    font.bold: true
                }
                Text {
                    text: pc.info.hint || ""
                    color: Theme.accentPrimary
                    font.pixelSize: 14
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Text {
                    text: pc.info.desc || ""
                    color: Theme.textDim
                    font.pixelSize: 15
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData

            screen: modelData
            readonly property bool isTarget: modelData.name === root.targetScreen

            visible: root.windowVisible && isTarget
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            WlrLayershell.namespace: "snowflake-welcome"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: (root.shown && isTarget)
                                         ? WlrKeyboardFocus.Exclusive
                                         : WlrKeyboardFocus.None

            readonly property real designW: 1440
            readonly property real designH: 820
            readonly property real sw: win.width > 0 ? win.width : win.screen.width
            readonly property real sh: win.height > 0 ? win.height : win.screen.height
            readonly property real fit: Math.max(0.4, Math.min(sw / designW, sh / designH))

            property real revealW: 0
            property real revealH: 0
            property real contentIn: 0
            property bool contentReady: false

            property real charge: 0
            property real launch: 0
            property real phase: 0
            readonly property bool onLaunchPage: root.page === root.lastPage
            readonly property real power: Math.max(charge, launch)

            function startCharge() {
                if (!onLaunchPage || !root.shown || launchAnim.running || launch > 0) return
                chargeDown.stop()
                chargeUp.duration = Math.max(1, 2800 * (1 - charge))
                chargeUp.restart()
            }

            function stopCharge() {
                if (launchAnim.running || launch > 0) return
                chargeUp.stop()
                chargeDown.restart()
            }

            function resetLaunch() {
                chargeUp.stop()
                chargeDown.stop()
                launchAnim.stop()
                charge = 0
                launch = 0
            }

            NumberAnimation {
                id: chargeUp
                target: win
                property: "charge"
                to: 1
                easing.type: Easing.InQuad
                onFinished: launchAnim.restart()
            }

            NumberAnimation {
                id: chargeDown
                target: win
                property: "charge"
                to: 0
                duration: 600
                easing.type: Easing.OutCubic
            }

            SequentialAnimation {
                id: launchAnim
                NumberAnimation { target: win; property: "launch"; to: 1; duration: 1100; easing.type: Easing.InCubic }
                ScriptAction { script: root.hide() }
            }

            FrameAnimation {
                running: win.visible && win.power > 0
                onTriggered: win.phase += frameTime * (0.15 + win.power * win.power * 2.6)
            }

            Connections {
                target: root
                function onPageChanged() { win.resetLaunch() }
            }

            SequentialAnimation {
                id: openAnim
                NumberAnimation { target: win; property: "revealW"; to: 1; duration: 420; easing.type: Easing.OutCubic }
                NumberAnimation { target: win; property: "revealH"; to: 1; duration: 640; easing.type: Easing.OutQuart }
                ScriptAction { script: win.contentReady = true }
                NumberAnimation { target: win; property: "contentIn"; to: 1; duration: 420; easing.type: Easing.OutCubic }
            }

            SequentialAnimation {
                id: closeAnim
                NumberAnimation { target: win; property: "contentIn"; to: 0; duration: 160; easing.type: Easing.InQuad }
                NumberAnimation { target: win; property: "revealH"; to: 0; duration: 340; easing.type: Easing.InCubic }
                NumberAnimation { target: win; property: "revealW"; to: 0; duration: 240; easing.type: Easing.InQuad }
            }

            Connections {
                target: root
                function onShownChanged() {
                    if (root.shown && win.isTarget) {
                        win.resetLaunch()
                        closeAnim.stop()
                        openAnim.restart()
                        Qt.callLater(() => keyScope.forceActiveFocus())
                    } else if (!root.shown) {
                        chargeUp.stop()
                        launchAnim.stop()
                        openAnim.stop()
                        win.contentReady = false
                        closeAnim.restart()
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width * win.revealW
                height: 3
                radius: 2
                color: Theme.accentPrimary
                visible: win.revealW > 0.001
                opacity: Math.max(0, 1 - win.revealH * 1.6)
            }

            Rectangle {
                id: stage
                anchors.centerIn: parent
                width: parent.width * win.revealW
                height: parent.height * win.revealH
                visible: win.revealH > 0.001
                clip: true
                radius: 6
                color: Qt.alpha(Theme.bgPanelBattery, 0.97)
                border.width: 2
                border.color: Theme.accentPrimary

                Item {
                    id: snowLayer
                    anchors.centerIn: parent
                    width: win.sw
                    height: win.sh
                    opacity: 1 - win.power

                    Repeater {
                        model: 36
                        delegate: Rectangle {
                            id: flake
                            required property int index
                            readonly property real sz: 3 + Math.random() * 8

                            width: sz
                            height: sz
                            radius: sz / 2
                            color: Theme.textMain
                            opacity: 0.12 + Math.random() * 0.4
                            x: Math.random() * snowLayer.width
                            y: -20

                            transform: Translate { id: sway; x: 0 }

                            SequentialAnimation {
                                running: win.visible
                                onRunningChanged: if (!running) flake.y = -20
                                PauseAnimation { duration: Math.random() * 9000 }
                                NumberAnimation {
                                    target: flake
                                    property: "y"
                                    from: -20
                                    to: snowLayer.height + 20
                                    duration: 7000 + Math.random() * 9000
                                    loops: Animation.Infinite
                                }
                            }

                            SequentialAnimation {
                                running: win.visible
                                loops: Animation.Infinite
                                NumberAnimation { target: sway; property: "x"; from: -22; to: 22; duration: 2200 + Math.random() * 2000; easing.type: Easing.InOutSine }
                                NumberAnimation { target: sway; property: "x"; from: 22; to: -22; duration: 2200 + Math.random() * 2000; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }

                Repeater {
                    model: 80
                    delegate: Rectangle {
                        id: streak
                        required property int index
                        readonly property real seed: Math.random()
                        readonly property real rate: 0.5 + Math.random()

                        visible: win.power > 0.02
                        x: ((index * 0.618034) % 1) * stage.width
                        y: ((seed + win.phase * rate) % 1) * (stage.height + height) - height
                        width: index % 5 === 0 ? 3 : 2
                        height: 3 + win.power * win.power * 240 * rate
                        radius: width / 2
                        color: index % 3 === 0 ? Theme.accentPrimary : Theme.textMain
                        opacity: win.power * 0.55
                    }
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    height: 5
                    width: stage.width * (root.page + 1) / root.pageTitles.length
                    color: Theme.accentPrimary
                    opacity: win.contentIn

                    Behavior on width { NumberAnimation { duration: 520; easing.type: Easing.OutCubic } }

                }

                FocusScope {
                    id: keyScope
                    anchors.fill: parent
                    focus: true

                    Keys.onReleased: event => {
                        if (event.isAutoRepeat) return
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            win.stopCharge()
                            event.accepted = true
                        }
                    }

                    Keys.onPressed: event => {
                        if (win.onLaunchPage && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
                            if (!event.isAutoRepeat) win.startCharge()
                            event.accepted = true
                            return
                        }
                        switch (event.key) {
                        case Qt.Key_Escape:
                            root.hide()
                            break
                        case Qt.Key_Right:
                        case Qt.Key_L:
                        case Qt.Key_Return:
                        case Qt.Key_Enter:
                        case Qt.Key_Space:
                            root.next()
                            break
                        case Qt.Key_Left:
                        case Qt.Key_H:
                        case Qt.Key_Backspace:
                            root.prev()
                            break
                        case Qt.Key_1:
                        case Qt.Key_2:
                        case Qt.Key_3:
                        case Qt.Key_4:
                        case Qt.Key_5:
                            root.page = Math.min(event.key - Qt.Key_1, root.lastPage)
                            break
                        default:
                            return
                        }
                        event.accepted = true
                    }

                    Item {
                        id: content
                        anchors.centerIn: parent
                        width: win.designW
                        height: win.designH
                        opacity: win.contentIn
                        scale: win.fit * (0.92 + 0.08 * win.contentIn)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 48
                            spacing: 20

                            RowLayout {
                                id: headerRow
                                Layout.fillWidth: true
                                spacing: 18

                                RevealFx {
                                    play: win.contentReady
                                    fromX: 0
                                    fromY: -34
                                }

                                SnowLogo {
                                    Layout.preferredWidth: 52
                                    Layout.preferredHeight: 52
                                    implicitWidth: 52
                                    implicitHeight: 52
                                    color: Theme.accentPrimary
                                }

                                Text {
                                    id: titleText
                                    text: root.pageTitles[root.page]
                                    color: Theme.textMain
                                    font.pixelSize: 38
                                    font.bold: true

                                    RevealFx {
                                        id: titleFx
                                        play: win.contentReady
                                        delay: 150
                                        fromX: 0
                                        fromY: 26
                                        duration: 480
                                    }

                                    Connections {
                                        target: root
                                        function onPageChanged() { if (win.contentReady) titleFx.replay() }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: I18n.tr("← →  листать   ·   Esc  закрыть   ·   ") + (root.page + 1) + " / " + root.pageTitles.length
                                    color: Theme.textDim
                                    font.family: root.monoFont
                                    font.pixelSize: 15
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 2
                                color: Theme.bgTrack
                                transform: Scale {
                                    origin.x: 0
                                    xScale: win.contentReady ? 1 : 0
                                    Behavior on xScale { NumberAnimation { duration: 800; easing.type: Easing.OutCubic } }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                PageSlot {
                                    anchors.fill: parent
                                    idx: 0
                                    current: root.page

                                    ColumnLayout {
                                        id: welcomePage
                                        anchors.fill: parent
                                        spacing: 22
                                        readonly property bool on: win.contentReady && root.page === 0

                                        Item { Layout.fillHeight: true }

                                        Item {
                                            id: logoBox
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: 150
                                            Layout.preferredHeight: 150

                                            RevealFx {
                                                play: welcomePage.on
                                                fromX: 0
                                                fromY: 60
                                                duration: 800
                                            }

                                            SnowLogo {
                                                id: bigLogo
                                                width: 150
                                                height: 150
                                                x: 0
                                                y: 0
                                                implicitWidth: 150
                                                implicitHeight: 150
                                                color: Theme.accentPrimary

                                                SequentialAnimation on y {
                                                    running: welcomePage.on
                                                    loops: Animation.Infinite
                                                    NumberAnimation { from: -9; to: 9; duration: 2200; easing.type: Easing.InOutSine }
                                                    NumberAnimation { from: 9; to: -9; duration: 2200; easing.type: Easing.InOutSine }
                                                }
                                            }
                                        }

                                        Item {
                                            id: wipe
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: wipeText.implicitWidth
                                            Layout.preferredHeight: wipeText.implicitHeight

                                            Item {
                                                id: wipeClip
                                                height: parent.height
                                                width: 0
                                                clip: true

                                                Text {
                                                    id: wipeText
                                                    text: "Simply beautiful - Snowflake"
                                                    color: Theme.textMain
                                                    font.pixelSize: 54
                                                    font.bold: true
                                                }
                                            }

                                            SequentialAnimation {
                                                id: wipeAnim
                                                PauseAnimation { duration: 450 }
                                                NumberAnimation {
                                                    target: wipeClip
                                                    property: "width"
                                                    from: 0
                                                    to: wipe.width
                                                    duration: 1100
                                                    easing.type: Easing.OutCubic
                                                }
                                            }

                                            Connections {
                                                target: welcomePage
                                                function onOnChanged() {
                                                    if (welcomePage.on) wipeAnim.restart()
                                                    else { wipeAnim.stop(); wipeClip.width = 0 }
                                                }
                                            }
                                        }

                                        Text {
                                            id: welcomeSub
                                            Layout.alignment: Qt.AlignHCenter
                                            horizontalAlignment: Text.AlignHCenter
                                            text: I18n.tr("Короткий тур по райсу: горячие клавиши, панели и хаб.\nЗаймёт минуту.")
                                            color: Theme.textDim
                                            font.pixelSize: 22
                                            lineHeight: 1.3

                                            RevealFx {
                                                play: welcomePage.on
                                                delay: 900
                                                fromY: 30
                                            }
                                        }

                                        Row {
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.topMargin: 14
                                            spacing: 10

                                            RevealFx {
                                                play: welcomePage.on
                                                delay: 1100
                                                fromY: 30
                                            }

                                            Repeater {
                                                model: I18n.languages
                                                delegate: Rectangle {
                                                    id: chip
                                                    required property var modelData
                                                    readonly property bool active: I18n.lang === modelData.id

                                                    width: chipText.implicitWidth + 32
                                                    height: 36
                                                    radius: 6
                                                    color: active ? Theme.accentPrimary
                                                                  : (chipMouse.containsMouse ? Qt.lighter(Theme.bgTrack, 1.25) : Theme.bgTrack)

                                                    Behavior on color { ColorAnimation { duration: 140 } }

                                                    Text {
                                                        id: chipText
                                                        anchors.centerIn: parent
                                                        text: chip.modelData.name
                                                        color: chip.active ? Theme.bgPanelBattery : Theme.textMain
                                                        font.pixelSize: 15
                                                        font.bold: chip.active
                                                    }

                                                    MouseArea {
                                                        id: chipMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: I18n.setLang(chip.modelData.id)
                                                    }
                                                }
                                            }
                                        }

                                        Row {
                                            id: welcomeHints
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.topMargin: 14
                                            spacing: 12

                                            RevealFx {
                                                play: welcomePage.on
                                                delay: 1200
                                                fromY: 30
                                            }

                                            KeyCap { label: "Enter" }
                                            Text {
                                                text: I18n.tr("— дальше")
                                                color: Theme.textDim
                                                font.pixelSize: 18
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            Item { width: 22; height: 1 }
                                            KeyCap { label: "Esc" }
                                            Text {
                                                text: I18n.tr("— пропустить")
                                                color: Theme.textDim
                                                font.pixelSize: 18
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Item { Layout.fillHeight: true }
                                    }
                                }

                                PageSlot {
                                    anchors.fill: parent
                                    idx: 1
                                    current: root.page

                                    HotkeyColumns {
                                        anchors.fill: parent
                                        columns: root.appsColumns
                                        active: win.contentReady && root.page === 1
                                    }
                                }

                                PageSlot {
                                    anchors.fill: parent
                                    idx: 2
                                    current: root.page

                                    HotkeyColumns {
                                        anchors.fill: parent
                                        columns: root.windowColumns
                                        active: win.contentReady && root.page === 2
                                    }
                                }

                                PageSlot {
                                    anchors.fill: parent
                                    idx: 3
                                    current: root.page

                                    GridLayout {
                                        anchors.fill: parent
                                        columns: 3
                                        columnSpacing: 18
                                        rowSpacing: 18

                                        Repeater {
                                            model: root.panelCards
                                            delegate: PanelCard {
                                                required property int index
                                                required property var modelData
                                                info: modelData
                                                order: index
                                                active: win.contentReady && root.page === 3
                                            }
                                        }
                                    }
                                }


                                PageSlot {
                                    anchors.fill: parent
                                    idx: 4
                                    current: root.page

                                    Item {
                                        id: pad
                                        anchors.fill: parent
                                        readonly property real shakeX: Math.sin(win.phase * 41) * win.charge * win.charge * 9
                                        readonly property real shakeY: Math.cos(win.phase * 53) * win.charge * win.charge * 6

                                        Item {
                                            id: ship
                                            width: 130
                                            height: 130
                                            x: (pad.width - width) / 2 + pad.shakeX
                                            y: 40 + pad.shakeY - win.charge * 26 - win.launch * (win.designH + 200)

                                            Repeater {
                                                model: 36
                                                delegate: Rectangle {
                                                    id: spark
                                                    required property int index
                                                    readonly property real seed: Math.random()
                                                    readonly property real side: Math.random() * 2 - 1
                                                    readonly property real t: (seed + win.phase * 1.8) % 1

                                                    width: 4 + (1 - t) * 8 * win.power
                                                    height: width
                                                    radius: width / 2
                                                    x: ship.width / 2 - width / 2 + side * (12 + t * 60)
                                                    y: ship.height - 14 + t * (40 + win.power * 210)
                                                    color: index % 3 === 0 ? Theme.textMain : Theme.accentPrimary
                                                    opacity: (1 - t) * Math.min(1, win.power * 1.6)
                                                }
                                            }

                                            SnowLogo {
                                                anchors.fill: parent
                                                color: Theme.accentPrimary
                                                rotation: win.phase * 90
                                            }
                                        }

                                        Item {
                                            id: launcher
                                            width: 260
                                            height: 260
                                            x: (pad.width - width) / 2 + pad.shakeX * 0.5
                                            y: 260 + pad.shakeY * 0.5
                                            opacity: 1 - win.launch

                                            Repeater {
                                                model: 3
                                                delegate: Rectangle {
                                                    required property int index
                                                    readonly property real t: (win.phase * 0.9 + index / 3) % 1

                                                    anchors.centerIn: parent
                                                    width: 190 + t * 260
                                                    height: width
                                                    radius: width / 2
                                                    color: "transparent"
                                                    border.width: 2
                                                    border.color: Theme.accentPrimary
                                                    opacity: (1 - t) * win.charge * 0.7
                                                }
                                            }

                                            Repeater {
                                                model: 60
                                                delegate: Rectangle {
                                                    required property int index

                                                    width: 4
                                                    height: 16
                                                    radius: 2
                                                    x: launcher.width / 2 - width / 2 + Math.sin(index * Math.PI / 30) * 118
                                                    y: launcher.height / 2 - height / 2 - Math.cos(index * Math.PI / 30) * 118
                                                    rotation: index * 6
                                                    color: index < win.charge * 60 ? Theme.accentPrimary : Theme.bgTrack
                                                }
                                            }

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 190
                                                height: 190
                                                radius: 95
                                                color: startMouse.containsMouse || win.charge > 0 ? Theme.accentPrimary : Theme.accentSecondary
                                                scale: 1 - (startMouse.pressed ? 0.05 : 0) + win.charge * 0.1

                                                Behavior on color { ColorAnimation { duration: 160 } }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: I18n.tr("Начать")
                                                    color: Theme.bgPanelBattery
                                                    font.pixelSize: 30
                                                    font.bold: true
                                                }

                                                MouseArea {
                                                    id: startMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onPressed: win.startCharge()
                                                    onReleased: win.stopCharge()
                                                    onCanceled: win.stopCharge()
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 540
                                            text: I18n.tr("Зажми и держи")
                                            color: Theme.textDim
                                            font.pixelSize: 20
                                            opacity: 1 - win.power
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                id: footerRow
                                Layout.fillWidth: true
                                spacing: 12

                                RevealFx {
                                    play: win.contentReady
                                    delay: 350
                                    fromX: 0
                                    fromY: 40
                                }

                                NavButton {
                                    text: I18n.tr("Пропустить")
                                    visible: root.page < root.lastPage
                                    onClicked: root.hide()
                                }

                                Item { Layout.fillWidth: true }

                                Row {
                                    spacing: 10
                                    Layout.alignment: Qt.AlignVCenter

                                    Repeater {
                                        model: root.pageTitles.length
                                        delegate: Rectangle {
                                            id: dot
                                            required property int index
                                            readonly property bool active: index === root.page

                                            width: active ? 34 : 10
                                            height: 10
                                            radius: 5
                                            color: active ? Theme.accentPrimary : Theme.bgTrack

                                            Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
                                            Behavior on color { ColorAnimation { duration: 200 } }

                                            MouseArea {
                                                anchors.fill: parent
                                                anchors.margins: -8
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.page = dot.index
                                            }
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                NavButton {
                                    text: I18n.tr("Назад")
                                    visible: root.page > 0
                                    onClicked: root.prev()
                                }

                                NavButton {
                                    primary: true
                                    opacity: win.onLaunchPage ? 0 : 1
                                    enabled: !win.onLaunchPage
                                    text: I18n.tr("Далее")
                                    onClicked: root.next()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

import QtQuick

Rectangle {
    id: btn

    required property string glyph
    required property var hub

    property int size: 30
    property bool filled: false
    property color glyphColor: btn.hub.textMain

    signal clicked

    implicitWidth: btn.size
    implicitHeight: btn.size
    radius: 6
    color: mouse.containsMouse ? btn.hub.accentSecondary
         : btn.filled ? btn.hub.accentPrimary : btn.hub.hoverColor
    scale: mouse.pressed ? 0.93 : 1.0

    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

    Text {
        anchors.centerIn: parent
        text: btn.glyph
        font.family: btn.hub.iconFont
        font.pixelSize: Math.round(btn.size * 0.46)
        color: mouse.containsMouse ? btn.hub.textMain : btn.filled ? btn.hub.bgPanel : btn.glyphColor

        Behavior on color { ColorAnimation { duration: 120 } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}

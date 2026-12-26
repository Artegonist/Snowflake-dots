import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

Scope {
    IpcHandler {
        target: "gestures"

        function toggle(): void { Gestures.toggle() }
        function on(): void { Gestures.setEnabled(true) }
        function off(): void { Gestures.setEnabled(false) }
    }

    PanelWindow {
        visible: Gestures.enabled || Gestures.status !== ""
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            right: true
        }
        margins {
            top: 35
            right: 8
        }
        implicitWidth: row.implicitWidth + 24
        implicitHeight: 32
        mask: Region {}

        WlrLayershell.namespace: "snowflake-gestures"
        WlrLayershell.layer: WlrLayer.Overlay

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: Theme.bgPanelBattery
            border.width: 2
            border.color: Theme.accentPrimary

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: Gestures.enabled ? Theme.accentPrimary : Theme.textDim
                }

                Text {
                    text: Gestures.label
                    color: Theme.textMain
                    font.pixelSize: 13
                }
            }
        }
    }
}

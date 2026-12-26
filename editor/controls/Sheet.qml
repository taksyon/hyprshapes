// editor/controls/Sheet.qml
// A dialog in the middle of the window, the rest dimmed.
import QtQuick
import qs

FocusScope {
    id: sheet

    property string title
    property real wide: 560
    property real high: 420
    default property alias content: body.data

    anchors.fill: parent
    visible: false
    z: 40

    function show() {
        visible = true;
        forceActiveFocus();
    }
    function close() {
        visible = false;
        closed();
    }
    signal closed
    Keys.onEscapePressed: close()

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Theme.dark ? 0.55 : 0.35)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: sheet.close()
            onWheel: wheel => wheel.accepted = true
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(sheet.wide, sheet.width - 40)
        height: Math.min(sheet.high, sheet.height - 40)
        radius: 12
        color: Theme.panel
        border.color: Theme.line
        MouseArea {
            anchors.fill: parent
        }
        Label {
            x: 18
            y: 14
            text: sheet.title
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }
        Btn {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            icon: "close"
            flat: true
            tip: "Close (Esc)"
            onClicked: sheet.close()
        }
        Item {
            id: body
            anchors.fill: parent
            anchors.margins: 18
            anchors.topMargin: 48
            anchors.bottomMargin: 16
        }
    }
}

// editor/controls/Btn.qml
// A button: an icon, a text or both. `on` for a switch that is on, `main`
// for the one thing a dialog is for.
import QtQuick
import qs

Rectangle {
    id: btn

    property string icon
    property string text
    property string tip
    property bool on: false
    property bool main: false
    property bool flat: false
    property int pad: text ? 10 : 6
    readonly property color ink: !enabled ? Theme.faint : main ? Theme.inkOnAccent : on ? Theme.accent : Theme.text
    signal clicked

    implicitHeight: Theme.row
    implicitWidth: Math.max(Theme.row, row.implicitWidth + pad * 2)
    radius: Theme.radius
    color: main && enabled ? (area.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent) : on ? Theme.accentSoft : area.containsMouse || area.pressed ? Theme.hover : flat ? "transparent" : Theme.raised
    opacity: enabled ? 1 : 0.6
    activeFocusOnTab: true
    border.width: activeFocus ? 1 : 0
    border.color: Theme.accent
    Accessible.role: Accessible.Button
    Accessible.name: text || tip
    Accessible.onPressAction: btn.clicked()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            btn.clicked();
            event.accepted = true;
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Icon {
            visible: btn.icon !== ""
            name: btn.icon
            color: btn.ink
            anchors.verticalCenter: parent.verticalCenter
        }
        Label {
            visible: btn.text !== ""
            text: btn.text
            color: btn.ink
            font.weight: btn.main ? Font.DemiBold : Font.Normal
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
        onContainsMouseChanged: Tips.show(btn, containsMouse ? btn.tip : "")
    }
}

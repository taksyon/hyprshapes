// editor/controls/Check.qml
// A switch with its text.
import QtQuick
import qs

Item {
    id: check

    property string text
    property bool on: false
    signal toggled

    implicitHeight: Theme.row
    implicitWidth: label.implicitWidth + 42
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.checked: on
    Keys.onSpacePressed: toggled()
    Keys.onReturnPressed: toggled()

    Rectangle {
        id: track
        width: 32
        height: 18
        radius: 9
        anchors.verticalCenter: parent.verticalCenter
        color: check.on ? Theme.accent : Theme.hover
        border.width: check.activeFocus ? 1 : 0
        border.color: Theme.text
        Rectangle {
            width: 14
            height: 14
            radius: 7
            y: 2
            x: check.on ? 16 : 2
            color: check.on ? Theme.inkOnAccent : Theme.dim
            Behavior on x {
                NumberAnimation {
                    duration: 100
                }
            }
        }
    }
    Label {
        id: label
        anchors.left: track.right
        anchors.leftMargin: 9
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: check.text
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: check.toggled()
    }
}

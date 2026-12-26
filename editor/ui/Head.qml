// editor/ui/Head.qml
// The heading of a section of the side panel, with room for buttons.
import QtQuick
import qs
import qs.controls

Item {
    id: head

    property string text
    default property alias extra: right.data

    width: parent ? parent.width : 0
    height: 30

    Label {
        anchors.verticalCenter: parent.verticalCenter
        text: head.text
        font.weight: Font.DemiBold
        font.pixelSize: Theme.normal
    }
    Row {
        id: right
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
    }
}

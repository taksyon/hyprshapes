// editor/controls/Segments.qml
// One of a few: options [{key, text}].
import QtQuick
import qs

Rectangle {
    id: seg

    property var options: []
    property string value
    signal picked(string key)

    implicitHeight: Theme.row
    // as wide as its longest text, for each
    implicitWidth: options.length * (options.reduce((n, o) => Math.max(n, o.text.length), 0) * 7.5 + 20) + 4
    radius: Theme.radius
    color: Theme.raised

    Row {
        id: row
        anchors.fill: parent
        anchors.margins: 2

        Repeater {
            model: seg.options
            Rectangle {
                id: one
                required property var modelData
                readonly property bool now: seg.value === modelData.key
                objectName: seg.objectName + "." + modelData.key
                height: row.height
                width: row.width / seg.options.length
                radius: Theme.radius - 2
                color: now ? (Theme.dark ? Theme.hover : Theme.panel) : "transparent"
                border.width: now || activeFocus ? 1 : 0
                border.color: activeFocus ? Theme.accent : Theme.line
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.text
                Accessible.checked: now
                Keys.onSpacePressed: seg.picked(modelData.key)
                Keys.onReturnPressed: seg.picked(modelData.key)

                Label {
                    id: label
                    anchors.centerIn: parent
                    text: one.modelData.text
                    color: one.now ? Theme.text : Theme.dim
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: seg.picked(one.modelData.key)
                }
            }
        }
    }
}

// editor/controls/Popup.qml
// A menu under a button: entries [{key, text, icon, note, off}]. Laid over
// the whole window by its owner, so a click beside it closes it.
import QtQuick
import qs

MouseArea {
    id: menu

    property var entries: []
    property var act: null
    property Item under: null

    anchors.fill: parent
    visible: false
    z: 50

    function open(item, list, then) {
        under = item;
        entries = list;
        act = then;
        const p = item.mapToItem(menu.parent, 0, item.height + 4);
        visible = true;
        box.x = Math.max(6, Math.min(menu.parent.width - box.width - 6, p.x));
        box.y = Math.max(6, Math.min(menu.parent.height - box.height - 6, p.y));
        box.forceActiveFocus();
    }
    function close() {
        visible = false;
    }
    onClicked: close()
    onWheel: wheel => wheel.accepted = true

    Rectangle {
        id: box
        width: Math.max(170, col.implicitWidth + 10)
        height: col.implicitHeight + 10
        radius: Theme.radius + 2
        color: Theme.panel
        border.color: Theme.line
        Keys.onEscapePressed: menu.close()

        Column {
            id: col
            x: 5
            y: 5
            Repeater {
                model: menu.entries
                Rectangle {
                    id: entry
                    required property var modelData
                    objectName: "menu." + modelData.key
                    implicitWidth: line.implicitWidth + 20
                    width: box.width - 10
                    height: Theme.row + 2
                    radius: Theme.radius
                    color: area.containsMouse && !modelData.off ? Theme.hover : "transparent"
                    opacity: modelData.off ? 0.45 : 1
                    Row {
                        id: line
                        x: 9
                        spacing: 9
                        anchors.verticalCenter: parent.verticalCenter
                        Icon {
                            name: entry.modelData.icon || ""
                            visible: name !== ""
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Label {
                            text: entry.modelData.text
                        }
                        Label {
                            text: entry.modelData.note || ""
                            color: Theme.dim
                            visible: text !== ""
                        }
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !entry.modelData.off
                        onClicked: {
                            menu.close();
                            menu.act(entry.modelData.key);
                        }
                    }
                }
            }
        }
    }
}

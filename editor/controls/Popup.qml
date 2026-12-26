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
    // the entry the keyboard is on
    property int at: -1

    anchors.fill: parent
    visible: false
    z: 50

    function open(item, list, then) {
        under = item;
        entries = list;
        act = then;
        const p = item.mapToItem(menu.parent, 0, item.height + 4);
        at = -1;
        visible = true;
        box.x = Math.max(6, Math.min(menu.parent.width - box.width - 6, p.x));
        box.y = Math.max(6, Math.min(menu.parent.height - box.height - 6, p.y));
        box.forceActiveFocus();
    }
    function close() {
        visible = false;
    }
    function choose(entry) {
        if (entry.off)
            return;
        close();
        act(entry.key);
    }
    function step(d) {
        at = at < 0 ? (d > 0 ? 0 : entries.length - 1) : (at + d + entries.length) % entries.length;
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
        Keys.onUpPressed: menu.step(-1)
        Keys.onDownPressed: menu.step(1)
        Keys.onTabPressed: menu.step(1)
        Keys.onReturnPressed: if (menu.at >= 0)
            menu.choose(menu.entries[menu.at])
        Keys.onSpacePressed: if (menu.at >= 0)
            menu.choose(menu.entries[menu.at])

        Column {
            id: col
            x: 5
            y: 5
            Repeater {
                model: menu.entries
                Rectangle {
                    id: entry
                    required property var modelData
                    required property int index
                    objectName: "menu." + modelData.key
                    implicitWidth: line.implicitWidth + 20
                    width: box.width - 10
                    height: Theme.row + 2
                    radius: Theme.radius
                    color: (area.containsMouse || menu.at === index) && !modelData.off ? Theme.hover : "transparent"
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
                        onContainsMouseChanged: if (containsMouse)
                            menu.at = entry.index
                        onClicked: menu.choose(entry.modelData)
                    }
                }
            }
        }
    }
}

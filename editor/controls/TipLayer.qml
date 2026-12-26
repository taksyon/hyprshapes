// editor/controls/TipLayer.qml
// Laid over the whole window: shows the tooltip a moment after the pointer
// came to rest on a button.
import QtQuick
import qs

Item {
    id: layer

    property bool shown: false

    Timer {
        id: wait
        interval: 500
        onTriggered: {
            if (!Tips.target)
                return;
            const p = Tips.target.mapToItem(layer, 0, 0);
            const below = p.y + Tips.target.height + 6;
            box.x = Math.max(6, Math.min(layer.width - box.width - 6, p.x + Tips.target.width / 2 - box.width / 2));
            box.y = below + box.height > layer.height ? p.y - box.height - 6 : below;
            layer.shown = true;
        }
    }
    Connections {
        target: Tips
        function onTextChanged() {
            layer.shown = false;
            if (Tips.text)
                wait.restart();
            else
                wait.stop();
        }
    }
    Rectangle {
        id: box
        width: tip.implicitWidth + 16
        height: tip.implicitHeight + 10
        radius: 6
        color: Theme.dark ? "#e8eaef" : "#23262d"
        opacity: layer.shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: 90
            }
        }
        Label {
            id: tip
            anchors.centerIn: parent
            text: Tips.text || " "
            font.pixelSize: Theme.small + 1
            color: Theme.dark ? "#1c1f26" : "#f3f4f7"
        }
    }
}

// editor/shim/PanelWindow.qml
// What a loaded widget gets for Quickshell's PanelWindow: the real one, but it
// stays hidden whatever the widget sets `visible` to (that lands on the
// property below), and the editor is told of it, to show its contentItem.
import QtQml

HiddenPanel {
    id: win

    property bool visible: true

    Component.onCompleted: Guests.add(win)
    Component.onDestruction: Guests.remove(win)
}

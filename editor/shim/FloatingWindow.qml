// editor/shim/FloatingWindow.qml
// What a loaded widget gets for Quickshell's FloatingWindow: the real one, but it
// stays hidden whatever the widget sets `visible` to (that lands on the
// property below), and the editor is told of it, to show its contentItem.
import QtQml

HiddenFloating {
    id: win

    property bool visible: true

    Component.onCompleted: Guests.add(win)
    Component.onDestruction: Guests.remove(win)
}

// editor/shim/Guests.qml
// The windows a loaded widget has made, in the order it made them.
pragma Singleton
import QtQml

QtObject {
    property var windows: []

    function add(win) {
        windows = windows.concat([win]);
    }
    function remove(win) {
        windows = windows.filter(w => w !== win);
    }
}

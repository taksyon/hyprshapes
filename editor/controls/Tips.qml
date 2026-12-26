// editor/controls/Tips.qml
// The one tooltip: what to say and under which item. TipLayer draws it.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    property Item target: null
    property string text: ""

    function show(item, what) {
        if (what) {
            target = item;
            text = what;
        } else if (target === item)
            text = "";
    }
}

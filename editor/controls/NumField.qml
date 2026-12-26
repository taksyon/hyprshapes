// editor/controls/NumField.qml
// One number of a spec, {v, pct, fromEnd}: its letter, the value, its unit
// (px or %) and the edge it is measured from. A plain number (cut:, the
// window's size) has `plain` set and only the value.
import QtQuick
import qs
import "../js/spec.mjs" as Spec

Row {
    id: num

    property string label
    property var value: ({ v: 0, pct: false, fromEnd: false })
    property bool plain: false
    property string axis: "x"
    property bool size: false
    property bool anchor: true
    property string unit: "px"
    signal given(real v)
    signal anchored(var how)

    readonly property string edge: size ? (value.fromEnd ? (axis === "x" ? "right" : "bottom") : "size") : axis === "x" ? (value.fromEnd ? "right" : "left") : value.fromEnd ? "bottom" : "top"

    spacing: 3

    function step(d) {
        num.given(Math.max(0, Number((value.v + d).toFixed(4))));
    }

    Label {
        text: num.label
        color: Theme.dim
        width: num.label ? 16 : 0
        height: Theme.row
        horizontalAlignment: Text.AlignHCenter
    }
    Field {
        id: field
        objectName: num.objectName + ".value"
        width: Math.max(44, num.width - (num.label ? 19 : 0) - (num.plain ? 0 : num.anchor ? 62 : 33))
        value: String(num.value.v)
        side: 7
        rightRoom: num.plain ? 14 : 0
        // "50%" or "-8" typed here says unit and edge as well
        onEdited: text => {
            const n = Spec.parseNum(text);
            if (!n)
                return;
            if (!num.plain && (n.pct && !num.value.pct || n.fromEnd && !num.value.fromEnd))
                num.anchored({ pct: n.pct || num.value.pct, fromEnd: n.fromEnd || num.value.fromEnd });
            num.given(n.v);
        }
        input.inputMethodHints: Qt.ImhFormattedNumbersOnly
        input.Keys.onUpPressed: event => num.step(event.modifiers & Qt.ShiftModifier ? 10 : 1)
        input.Keys.onDownPressed: event => num.step(event.modifiers & Qt.ShiftModifier ? -10 : -1)

        Label {
            visible: num.plain
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: num.unit
            color: Theme.faint
            font.pixelSize: Theme.small
        }
        WheelHandler {
            enabled: field.input.activeFocus
            onWheel: event => num.step(event.angleDelta.y > 0 ? 1 : -1)
        }
    }
    Btn {
        visible: !num.plain
        objectName: num.objectName + ".unit"
        width: 30
        pad: 2
        text: num.value.pct ? "%" : "px"
        tip: num.value.pct ? "Per cent of the window: write it in px" : "Px: write it in per cent of the window"
        onClicked: num.anchored({ pct: !num.value.pct })
    }
    Btn {
        visible: !num.plain && num.anchor
        objectName: num.objectName + ".edge"
        width: 26
        pad: 2
        icon: num.edge
        on: !!num.value.fromEnd
        tip: num.size ? (num.value.fromEnd ? "Reaches to this far from the far edge: make it a fixed size" : "A size: make it reach to the far edge")
            : "Measured from the " + num.edge + ": measure from the other edge"
        onClicked: num.anchored({ fromEnd: !num.value.fromEnd })
    }
}

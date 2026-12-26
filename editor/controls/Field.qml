// editor/controls/Field.qml
// A line of text to type. `value` is what it shows; edited(text) comes on
// Enter and when it loses the focus, typed(text) on every key.
import QtQuick
import qs

Rectangle {
    id: field

    property string value
    property string hint
    property bool mono: false
    property bool bad: false
    property alias input: input
    property alias readOnly: input.readOnly
    property int side: 8
    property real rightRoom: 0
    signal edited(string text)
    signal typed(string text)

    implicitHeight: Theme.row
    implicitWidth: 120
    radius: Theme.radius
    color: Theme.field
    border.width: 1
    border.color: bad ? Theme.error : input.activeFocus ? Theme.accent : Theme.line

    onValueChanged: if (input.text !== value) {
        // (typed text the owner writes another way, a ~ say: the cursor stays at its end)
        const typing = input.activeFocus && input.cursorPosition === input.text.length;
        input.text = value;
        input.cursorPosition = typing ? input.text.length : 0;
    }

    function commit() {
        if (input.text !== value)
            edited(input.text);
        // what was refused goes back to what stands
        input.text = Qt.binding(() => field.value);
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: field.side
        anchors.rightMargin: field.side + field.rightRoom
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text
        selectionColor: Theme.accent
        selectedTextColor: Theme.inkOnAccent
        font.pixelSize: Theme.normal
        font.family: field.mono ? Theme.mono : Application.font.family
        clip: true
        selectByMouse: true
        activeFocusOnTab: true
        text: field.value
        onTextEdited: field.typed(text)
        onFocusChanged: {
            if (focus)
                selectAll();
            else {
                field.commit();
                deselect();
            }
        }
        Keys.onReturnPressed: {
            field.commit();
            selectAll();
        }
        Keys.onEnterPressed: {
            field.commit();
            selectAll();
        }
        // the typing given up; an owner that closes on it has its own handler
        Keys.onEscapePressed: {
            input.text = field.value;
            input.focus = false;
        }
    }
    Label {
        anchors.fill: input
        text: field.hint
        color: Theme.faint
        visible: input.text === "" && !input.preeditText
    }
}

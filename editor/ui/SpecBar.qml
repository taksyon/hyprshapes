// editor/ui/SpecBar.qml
// Under the canvas: the spec to read, type and paste, and the Lua it makes.
import QtQuick
import qs
import qs.controls
import "../js/model.mjs" as Model

Rectangle {
    id: bar

    required property Doc doc
    property string form: "rule"
    property string field: "class"
    property string name: "my-widget"
    property bool sized: false
    readonly property string lua: Model.luaText(bar.form, doc.text, { field: bar.field, value: bar.name || "my-widget" }, bar.sized ? { w: doc.w, h: doc.h } : null)
    signal copied(string text, string what)
    signal saving

    color: Theme.panel

    function edit() {
        spec.forceActiveFocus();
        spec.selectAll();
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.line
    }

    Item {
        id: left
        x: 14
        y: 10
        // half each, but for a narrow window: the Lua's buttons need their room
        readonly property real both: parent.width - 42
        width: Math.max(150, Math.min(both / 2, both - 426))
        height: parent.height - 24

        Row {
            id: head
            width: parent.width
            height: Theme.row
            Label {
                text: "Spec"
                font.weight: Font.DemiBold
                height: parent.height
                width: parent.width - copy.width
            }
            Btn {
                id: copy
                objectName: "copySpec"
                icon: "copy"
                text: "Copy spec"
                tip: "Ctrl+C on the canvas"
                onClicked: bar.copied(bar.doc.text, "Spec copied")
            }
        }
        Rectangle {
            anchors.top: head.bottom
            anchors.topMargin: 8
            anchors.bottom: parent.bottom
            anchors.bottomMargin: problem.visible ? problem.height + 6 : 0
            width: parent.width
            radius: Theme.radius
            color: Theme.field
            border.color: bar.doc.parseError ? Theme.error : spec.activeFocus ? Theme.accent : Theme.line
            Flickable {
                id: view
                anchors.fill: parent
                anchors.margins: 9
                contentHeight: spec.height
                contentWidth: width
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: spec
                    objectName: "spec"
                    width: view.width
                    height: Math.max(implicitHeight, view.height)
                    wrapMode: TextEdit.Wrap
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.inkOnAccent
                    font.family: Theme.mono
                    font.pixelSize: Theme.normal
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    Accessible.name: "Spec"
                    // typed text goes in as it is typed; from elsewhere it
                    // comes back only when it is another
                    property bool mine: false
                    onTextChanged: {
                        if (mine)
                            return;
                        const t = Model.specFromPaste(text);
                        bar.doc.setText(t, "text");
                    }
                    function take() {
                        if (text === bar.doc.text || (activeFocus && Model.specFromPaste(text) === bar.doc.text))
                            return;
                        mine = true;
                        text = bar.doc.text;
                        mine = false;
                    }
                    Component.onCompleted: take()
                    // (focus, not activeFocus: another window on top is no
                    // reason to drop what is half typed)
                    onFocusChanged: if (!focus) {
                        bar.doc.parseError = "";
                        take();
                    }
                    onCursorRectangleChanged: {
                        const r = cursorRectangle;
                        if (r.y < view.contentY)
                            view.contentY = r.y;
                        else if (r.y + r.height > view.contentY + view.height)
                            view.contentY = r.y + r.height - view.height;
                    }
                    Connections {
                        target: bar.doc
                        function onTextChanged() {
                            spec.take();
                        }
                    }
                    // one line in, one line out; Tab goes on to the next field
                    Keys.onReturnPressed: event => event.accepted = true
                    Keys.onTabPressed: nameField.input.forceActiveFocus()
                    Keys.onEscapePressed: spec.focus = false
                    // the whole history is one: the text has none of its own
                    Keys.onPressed: event => {
                        if (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_Z || event.key === Qt.Key_Y)) {
                            if (event.key === Qt.Key_Y || event.modifiers & Qt.ShiftModifier)
                                bar.doc.redo();
                            else if (bar.doc.parseError) {
                                // back to the last text that was a spec
                                bar.doc.parseError = "";
                                mine = true;
                                text = bar.doc.text;
                                mine = false;
                            } else
                                bar.doc.undo();
                            event.accepted = true;
                        }
                    }
                }
            }
        }
        Label {
            id: problem
            objectName: "parseError"
            anchors.bottom: parent.bottom
            width: parent.width
            visible: bar.doc.parseError !== ""
            text: bar.doc.parseError
            color: Theme.error
        }
    }

    Item {
        anchors.left: left.right
        anchors.leftMargin: 14
        y: 10
        width: left.both - left.width
        height: left.height

        Row {
            id: head2
            width: parent.width
            height: Theme.row
            spacing: 6
            Segments {
                id: forms
                objectName: "form"
                value: bar.form
                options: [{ key: "rule", text: "Rule" }, { key: "set", text: "set()" }]
                onPicked: k => bar.form = k
            }
            Segments {
                id: fields
                objectName: "field"
                value: bar.field
                options: [{ key: "class", text: "class" }, { key: "title", text: "title" }]
                onPicked: k => bar.field = k
            }
            Field {
                id: nameField
                objectName: "matchName"
                width: Math.max(60, parent.width - forms.width - fields.width - copy2.width - save.width - 24)
                value: bar.name
                hint: "my-widget"
                onTyped: t => bar.name = t
            }
            Btn {
                id: copy2
                objectName: "copyLua"
                icon: "copy"
                text: head2.width < 420 ? "" : "Copy"
                tip: "Copy the Lua (Ctrl+Shift+C)"
                onClicked: bar.copied(bar.lua, "Lua copied")
            }
            Btn {
                id: save
                objectName: "save"
                icon: "save"
                tip: "Save as a file (Ctrl+S)"
                onClicked: bar.saving()
            }
        }
        Rectangle {
            anchors.top: head2.bottom
            anchors.topMargin: 8
            anchors.bottom: parent.bottom
            width: parent.width
            radius: Theme.radius
            color: Theme.raised
            Flickable {
                id: view2
                anchors.fill: parent
                anchors.margins: 9
                anchors.bottomMargin: floats.visible ? 32 : 9
                contentHeight: out.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: out
                    objectName: "lua"
                    width: view2.width
                    wrapMode: TextEdit.Wrap
                    readOnly: true
                    selectByMouse: true
                    text: bar.lua
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.inkOnAccent
                    font.family: Theme.mono
                    font.pixelSize: Theme.normal
                    textFormat: TextEdit.PlainText
                }
            }
            Check {
                id: floats
                objectName: "sized"
                visible: bar.form === "rule"
                x: 9
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3
                text: "Float it at " + bar.doc.w + " \u00d7 " + bar.doc.h
                on: bar.sized
                onToggled: bar.sized = !bar.sized
            }
        }
    }
}

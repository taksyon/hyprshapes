// editor/ui/OpenSheet.qml
// Picks the widget to put under the outline. A .qml file is a program: the
// sheet says so, and nothing runs before its button is pressed.
import QtQuick
import qs
import qs.controls

Sheet {
    id: sheet

    property string path: ""
    readonly property bool qml: /^\/.*\.qml$/i.test(path)
    readonly property bool picture: /^\/.*\.(png|jpe?g|webp|svg|gif|bmp)$/i.test(path)
    signal opened(string path)

    title: "Put a widget inside"
    wide: 620
    high: 560

    function ask(p) {
        path = p;
        show();
        field.input.forceActiveFocus();
        field.input.cursorPosition = field.input.text.length;
        field.input.deselect();
    }
    function go() {
        if (!qml && !picture)
            return;
        const p = path;
        close();
        opened(p);
    }

    Field {
        id: field
        objectName: "openPath"
        width: parent.width
        mono: true
        value: sheet.path
        hint: "/path/to/widget.qml"
        onTyped: t => sheet.path = files.full(t)
        input.Keys.onReturnPressed: sheet.go()
        input.Keys.onEscapePressed: sheet.close()
    }
    FileList {
        id: files
        anchors.top: field.bottom
        anchors.topMargin: 8
        anchors.bottom: warning.top
        anchors.bottomMargin: 10
        width: parent.width
        path: sheet.path
        filters: ["*.qml", "*.png", "*.jpg", "*.jpeg", "*.webp", "*.svg"]
        onPicked: p => sheet.path = p
        onChosen: p => {
            // a program still wants its button
            sheet.path = p;
            if (sheet.picture)
                sheet.go();
        }
    }
    Rectangle {
        id: warning
        anchors.bottom: buttons.top
        anchors.bottomMargin: 12
        width: parent.width
        height: words.implicitHeight + 18
        radius: Theme.radius
        color: sheet.picture ? Theme.raised : Theme.errorSoft
        Icon {
            x: 11
            y: 10
            name: sheet.picture ? "image" : "warn"
            color: sheet.picture ? Theme.dim : Theme.error
        }
        Label {
            id: words
            x: 38
            y: 9
            width: parent.width - 48
            wrapMode: Text.Wrap
            text: sheet.picture ? "A picture (a screenshot of the widget, say) is shown at its own size."
                : "Loading a .qml file runs it: its code, and every program it starts, runs as you, inside this editor, and again whenever the file changes. Load only a file you trust. One that hangs or crashes takes the editor with it; your shape is kept."
        }
    }
    Row {
        id: buttons
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        spacing: 8
        Btn {
            text: "Cancel"
            onClicked: sheet.close()
        }
        Btn {
            objectName: "openGo"
            main: true
            enabled: sheet.qml || sheet.picture
            text: sheet.picture ? "Show the picture" : "Run and show it"
            onClicked: sheet.go()
        }
    }
}

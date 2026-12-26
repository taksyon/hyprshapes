// editor/ui/SaveSheet.qml
// Writes the spec or its Lua to a file the user names. A file that is there
// is replaced only when asked twice, Hyprland's own config never.
import QtQuick
import Quickshell.Io
import qs
import qs.controls

Sheet {
    id: sheet

    property string path: ""
    property string lua: ""
    property string spec: ""
    property string what: "lua"
    property bool exists: false
    property string error: ""
    readonly property bool config: /\/hyprland\.(lua|conf)$/.test(path)
    readonly property bool named: /^\/.*[^\/]$/.test(path)
    signal saved(string path)

    title: "Save as"
    wide: 620
    high: 480

    function ask() {
        error = "";
        exists = false;
        show();
        field.input.forceActiveFocus();
    }
    function go() {
        error = "";
        if (!named || config)
            return;
        if (!exists) {
            probe.exec(["test", "-e", path]);
            return;
        }
        write();
    }
    function write() {
        // afresh: it would not write what it thinks is there already
        file.path = "";
        file.path = path;
        file.setText((what === "lua" ? "-- made with hyprshapes-editor; needs: local hyprshapes = require(\"hyprshapes\")\n" + lua : spec) + "\n");
    }
    onPathChanged: exists = false

    Process {
        id: probe
        onExited: code => {
            sheet.exists = code === 0;
            if (code !== 0)
                sheet.write();
        }
    }
    FileView {
        id: file
        preload: false
        printErrors: false
        onSaved: {
            sheet.close();
            sheet.saved(sheet.path);
        }
        onSaveFailed: e => sheet.error = "Could not write it: " + FileViewError.toString(e)
    }

    Segments {
        id: kind
        value: sheet.what
        options: [{ key: "lua", text: "Hyprland Lua" }, { key: "spec", text: "Spec only" }]
        onPicked: k => sheet.what = k
    }
    Field {
        id: field
        objectName: "savePath"
        anchors.top: kind.bottom
        anchors.topMargin: 8
        width: parent.width
        mono: true
        value: sheet.path
        onTyped: t => sheet.path = files.full(t)
        input.Keys.onReturnPressed: sheet.go()
        input.Keys.onEscapePressed: sheet.close()
    }
    FileList {
        id: files
        anchors.top: field.bottom
        anchors.topMargin: 8
        anchors.bottom: words.top
        anchors.bottomMargin: 8
        width: parent.width
        path: sheet.path
        filters: ["*.lua", "*.txt"]
        onPicked: p => sheet.path = p
    }
    Label {
        id: words
        objectName: "saveNote"
        anchors.bottom: buttons.top
        anchors.bottomMargin: 10
        width: parent.width
        wrapMode: Text.Wrap
        color: sheet.error || sheet.exists || sheet.config ? Theme.error : Theme.dim
        text: sheet.error ? sheet.error
            : sheet.config ? "That is Hyprland's own config: this editor does not write to it. Copy the rule into it, or save beside it and dofile() that."
            : !sheet.named ? "Give the file's whole path, from / or ~/."
            : sheet.exists ? "This file is there already. Replace all of it?" : "A new file with just this in it."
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
            objectName: "saveGo"
            main: true
            enabled: sheet.named && !sheet.config
            text: sheet.exists ? "Replace it" : "Save"
            onClicked: sheet.go()
        }
    }
}

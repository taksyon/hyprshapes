// editor/ui/FileList.qml
// The directory in `path`'s first part, to pick a file from. `path` is what
// the owner's field has; picked(path) comes on a click, a directory's with
// a / at the end.
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs
import qs.controls

Rectangle {
    id: list

    property string path
    property var filters: ["*"]
    signal picked(string path)
    signal chosen(string path)
    // a path as it may be typed or pasted: a file:// URL, or from ~
    function full(typed) {
        const p = /^file:\/\//.test(typed) ? decodeURIComponent(typed.substring(7)) : typed;
        return p.replace(/^~(?=\/)/, Quickshell.env("HOME"));
    }
    readonly property string dir: path.substring(0, path.lastIndexOf("/") + 1) || "/"

    radius: Theme.radius
    color: Theme.field
    border.color: Theme.line
    clip: true

    FolderListModel {
        id: files
        folder: "file://" + list.dir.split("/").map(encodeURIComponent).join("/")
        nameFilters: list.filters
        showDirsFirst: true
        showDotAndDotDot: false
        showHidden: false
    }
    ListView {
        id: rows
        anchors.fill: parent
        anchors.margins: 4
        model: files
        boundsBehavior: Flickable.StopAtBounds
        header: Entry {
            visible: list.dir !== "/"
            height: visible ? 26 : 0
            name: ".."
            dir: true
            onPicked: list.picked(list.dir.replace(/[^\/]*\/$/, ""))
        }
        delegate: Entry {
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            name: fileName
            dir: fileIsDir
            now: filePath === list.path
            onPicked: list.picked(filePath + (fileIsDir ? "/" : ""))
            onChosen: if (!fileIsDir)
                list.chosen(filePath)
        }
    }

    ScrollMark {
        view: rows
    }

    component Entry: Rectangle {
        id: entry
        property string name
        property bool dir: false
        property bool now: false
        signal picked
        signal chosen
        width: ListView.view ? ListView.view.width : 0
        height: 26
        radius: 5
        color: now ? Theme.accentSoft : over.containsMouse ? Theme.raised : "transparent"
        Icon {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            name: entry.dir ? "folder" : /\.(png|jpe?g|webp|svg)$/i.test(entry.name) ? "image" : "file"
            color: Theme.dim
        }
        Label {
            x: 32
            width: parent.width - 40
            anchors.verticalCenter: parent.verticalCenter
            text: entry.name
        }
        MouseArea {
            id: over
            anchors.fill: parent
            hoverEnabled: true
            onClicked: entry.picked()
            onDoubleClicked: entry.chosen()
        }
    }
}

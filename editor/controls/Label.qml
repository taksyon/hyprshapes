// editor/controls/Label.qml
import QtQuick
import qs

// Plain text always: what is shown may come out of a clipboard, a file's
// name or an error, and none of that is markup.
Text {
    textFormat: Text.PlainText
    color: Theme.text
    font.pixelSize: Theme.normal
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}

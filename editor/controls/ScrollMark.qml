// editor/controls/ScrollMark.qml
// How far a Flickable is scrolled, at its right edge; nothing when all of it
// fits. To look at, not to drag: put it beside the Flickable, over it.
import QtQuick
import qs

Rectangle {
    required property Flickable view

    visible: view.visible && view.contentHeight > view.height + 1
    anchors.right: view.right
    anchors.rightMargin: 2
    y: view.y + 2 + (view.height - 4 - height) * Math.max(0, Math.min(1, (view.contentY - view.originY) / (view.contentHeight - view.height)))
    width: 3
    height: Math.max(18, (view.height - 4) * view.height / view.contentHeight)
    radius: 1.5
    color: Theme.faint
    opacity: 0.7
}

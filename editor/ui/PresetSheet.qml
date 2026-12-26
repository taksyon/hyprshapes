// editor/ui/PresetSheet.qml
import QtQuick
import qs
import qs.controls
import "../js/spec.mjs" as Spec
import "../js/presets.mjs" as Presets

Sheet {
    id: sheet

    signal picked(var preset)

    title: "Start from"
    wide: 900
    high: 390

    Item {
        anchors.fill: parent

        Column {
            id: col
            width: parent.width
            spacing: 10
            Repeater {
                model: [{ text: "Plain shapes", list: Presets.PLAIN }, { text: "The examples", list: Presets.EXAMPLES }]
                Column {
                    id: group
                    required property var modelData
                    width: col.width
                    spacing: 8
                    Label {
                        text: group.modelData.text
                        color: Theme.dim
                    }
                    Grid {
                        columns: 6
                        spacing: 10
                        Repeater {
                            model: group.modelData.list
                            Rectangle {
                                id: card
                                required property var modelData
                                readonly property real zoom: Math.min((width - 28) / modelData.w, 82 / modelData.h)
                                objectName: "preset." + modelData.name
                                width: (col.width - 50) / 6
                                height: 128
                                radius: 9
                                color: over.containsMouse || activeFocus ? Theme.hover : Theme.raised
                                activeFocusOnTab: true
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.name
                                Keys.onReturnPressed: pick()
                                Keys.onSpacePressed: pick()
                                function pick() {
                                    sheet.close();
                                    sheet.picked(modelData);
                                }
                                Outline {
                                    x: (card.width - card.modelData.w * card.zoom) / 2
                                    y: 12 + (82 - card.modelData.h * card.zoom) / 2
                                    width: card.modelData.w * card.zoom
                                    height: card.modelData.h * card.zoom
                                    zoom: card.zoom
                                    contours: Spec.resolve(Spec.parse(card.modelData.spec).spec, card.modelData.w, card.modelData.h, null).contours
                                    fill: Theme.accentSoft
                                    stroke: Theme.accent
                                    strokeWidth: 1.5
                                }
                                Label {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 9
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: card.modelData.name
                                }
                                MouseArea {
                                    id: over
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: card.pick()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

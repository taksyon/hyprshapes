// editor/controls/Icon.qml
// Line icons on a 24 px grid, drawn as paths so they take any colour.
import QtQuick
import QtQuick.Shapes
import qs

Item {
    id: icon

    property string name
    property color color: Theme.text
    property real size: 16
    readonly property var paths: ({
        "undo": "M9 14 L4 9 L9 4 M4 9 H14 A6 6 0 0 1 14 21 H10",
        "redo": "M15 14 L20 9 L15 4 M20 9 H10 A6 6 0 0 0 10 21 H14",
        "grid": "M4 4 H20 V20 H4 Z M4 12 H20 M12 4 V20",
        "snap": "M5 4 V12 A7 7 0 0 0 19 12 V4 H14 V12 A2 2 0 0 1 10 12 V4 Z M5 8 H10 M14 8 H19",
        "plus": "M12 5 V19 M5 12 H19",
        "minus": "M5 12 H19",
        "close": "M6 6 L18 18 M18 6 L6 18",
        "fit": "M4 9 V4 H9 M15 4 H20 V9 M20 15 V20 H15 M9 20 H4 V15",
        "sun": "M12 8 A4 4 0 1 0 12 16 A4 4 0 1 0 12 8 M12 2 V4 M12 20 V22 M2 12 H4 M20 12 H22 M5 5 L6.4 6.4 M17.6 17.6 L19 19 M19 5 L17.6 6.4 M6.4 17.6 L5 19",
        "moon": "M20 14 A8 8 0 1 1 10 4 A6.5 6.5 0 0 0 20 14 Z",
        "file": "M6 3 H14 L19 8 V21 H6 Z M14 3 V8 H19",
        "folder": "M3 6 H9 L11 8.5 H21 V19 H3 Z",
        "image": "M4 5 H20 V19 H4 Z M4 16 L9 11 L13 15 L16 12.5 L20 16 M15.5 9 A0.6 0.6 0 1 0 15.5 9.1",
        "reload": "M20 12 A8 8 0 1 1 17.5 6.2 M20 3 V8 H15",
        "pointer": "M6 3 L18 13 H12 L9.5 19 Z",
        "play": "M7 4 L19 12 L7 20 Z",
        "stop": "M6 6 H18 V18 H6 Z",
        "copy": "M9 9 H20 V20 H9 Z M5 15 H4 V4 H15 V5",
        "save": "M12 4 V15 M7 10 L12 15 L17 10 M4 20 H20",
        "check": "M5 13 L10 18 L19 7",
        "down": "M6 9 L12 15 L18 9",
        "warn": "M12 4 L21 20 H3 Z M12 10 V14 M12 17 V17.4",
        "presets": "M4 4 H10 V10 H4 Z M14 4 H20 V10 H14 Z M4 14 H10 V20 H4 Z M17 13.5 L20.5 20 H13.5 Z",
        "try": "M3 5 H21 V19 H3 Z M3 9 H21 M10 11.5 L15 14.2 L10 17 Z",
        "rect": "M4 5 H20 V19 H4 Z",
        "rects": "M4 9 H20 V20 H4 Z M6 9 V4 H13 V9",
        "poly": "M12 4 L21 11 L17 20 H7 L3 11 Z",
        "ellipse": "M12 5 A9 7 0 1 0 12 19 A9 7 0 1 0 12 5",
        "cross": "M9 3 H15 V9 H21 V15 H15 V21 H9 V15 H3 V9 H9 Z",
        "hole": "M4 4 H20 V20 H4 Z M9 9 H15 V15 H9 Z",
        "input": "M4 4 H8 M11 4 H15 M18 4 H20 V7 M20 10 V14 M20 17 V20 H17 M14 20 H10 M7 20 H4 V17 M4 14 V10 M4 7 V4",
        "left": "M5 4 V20 M9 12 H20 M13 8 L9 12 L13 16",
        "right": "M19 4 V20 M15 12 H4 M11 8 L15 12 L11 16",
        "top": "M4 5 H20 M12 9 V20 M8 13 L12 9 L16 13",
        "bottom": "M4 19 H20 M12 15 V4 M8 11 L12 15 L16 11",
        "size": "M4 12 H20 M7 9 L4 12 L7 15 M17 9 L20 12 L17 15"
    })

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24
        height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: icon.color
            strokeWidth: 1.8
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: icon.paths[icon.name] || ""
            }
        }
    }
}

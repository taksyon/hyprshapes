// editor/ui/Outline.qml
// Contours ([[{x, y}]] in window px) as one path, even-odd, scaled to the
// screen. `around` ({w, h}) turns it inside out: everything of that box but
// the shape.
import QtQuick
import QtQuick.Shapes

Shape {
    id: shape

    property var contours: []
    property real zoom: 1
    property var around: null
    property alias stroke: path.strokeColor
    property alias strokeWidth: path.strokeWidth
    property alias fill: path.fillColor
    property bool dashed: false

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        id: path
        fillRule: ShapePath.OddEvenFill
        joinStyle: ShapePath.MiterJoin
        miterLimit: 3
        strokeStyle: shape.dashed ? ShapePath.DashLine : ShapePath.SolidLine
        dashPattern: [4, 3]
        strokeColor: "transparent"
        fillColor: "transparent"

        PathMultiline {
            paths: {
                const z = shape.zoom;
                const out = shape.contours.filter(c => c.length > 1).map(c => c.concat([c[0]]).map(p => Qt.point(p.x * z, p.y * z)));
                if (shape.around) {
                    const w = shape.around.w * z, h = shape.around.h * z;
                    out.push([Qt.point(0, 0), Qt.point(w, 0), Qt.point(w, h), Qt.point(0, h), Qt.point(0, 0)]);
                }
                return out;
            }
        }
    }
}

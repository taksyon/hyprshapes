// editor/ui/Stage.qml
// The canvas: the sample window with the widget in it, the outline over it,
// and the handles. One MouseArea does all the pointing: what a press takes
// hold of is looked up in `handles` (Model.handles), then the parts.
import QtQuick
import qs
import qs.controls
import "../js/spec.mjs" as Spec
import "../js/model.mjs" as Model

FocusScope {
    id: stage

    required property Doc doc
    property alias guest: guest
    // the pointer goes to the widget, not the shape
    property bool using: false
    property bool still: false

    property real zoom: 1
    property bool fitted: true
    property point pan: Qt.point(0, 0)
    readonly property real ox: Math.round((width - doc.w * zoom) / 2 + pan.x)
    readonly property real oy: Math.round((height - doc.h * zoom) / 2 + pan.y)

    property var guides: []
    property var grabbed: null
    readonly property var handles: using ? [] : Model.handles(doc.spec, doc.sel, doc.w, doc.h, doc.shape.sharp, 20 / zoom)
    readonly property var frameHandles: [
        { kind: "frame", which: "e", x: doc.w, y: doc.h / 2, dx: 12, dy: 0 },
        { kind: "frame", which: "s", x: doc.w / 2, y: doc.h, dx: 0, dy: 12 },
        { kind: "frame", which: "se", x: doc.w, y: doc.h, dx: 12, dy: 12 }
    ]
    signal asked(string what)

    clip: true

    function fit() {
        zoom = Math.max(0.05, Math.min(3, (width - 90) / doc.w, (height - 110) / doc.h));
        pan = Qt.point(0, 0);
        fitted = true;
    }
    function refit() {
        if (fitted && !grabbed)
            fit();
    }
    // zoomed by f with the point at cx, cy staying where it is
    function zoomBy(f, cx, cy) {
        const z = Math.max(0.05, Math.min(16, zoom * f));
        const px = (cx - ox) / zoom, py = (cy - oy) / zoom;
        zoom = z;
        pan = Qt.point(cx - px * z - (width - doc.w * z) / 2, cy - py * z - (height - doc.h * z) / 2);
        fitted = false;
    }
    onWidthChanged: refit()
    onHeightChanged: refit()
    Connections {
        target: stage.doc
        function onWChanged() {
            Qt.callLater(stage.refit);
        }
        function onHChanged() {
            Qt.callLater(stage.refit);
        }
    }

    // the drag given up: all as it was before it
    function cancel() {
        const g = grabbed;
        grabbed = null;
        guides = [];
        telling = "";
        if (g)
            doc.restore(g.begin);
        Qt.callLater(refit);
    }

    // the handle at a place on the canvas; points win over the middles
    function handleAt(x, y) {
        let best = null, far = 11;
        for (const h of frameHandles.concat(handles)) {
            const hx = ox + h.x * zoom + (h.dx || 0), hy = oy + h.y * zoom + (h.dy || 0);
            const d = Math.max(Math.abs(hx - x), Math.abs(hy - y)) + (h.kind === "mid" ? 2 : h.kind === "frame" ? 1 : 0);
            if (d < far) {
                far = d;
                best = h;
            }
        }
        return best;
    }

    // what is behind a see-through window
    Rectangle {
        anchors.fill: parent
        color: Theme.stage
    }
    Image {
        x: stage.ox
        y: stage.oy
        width: stage.doc.w * stage.zoom
        height: stage.doc.h * stage.zoom
        fillMode: Image.Tile
        horizontalAlignment: Image.AlignLeft
        verticalAlignment: Image.AlignTop
        source: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAQAAAC1+jfqAAAAGUlEQVR42mNoEESDDKiQYaQoQIdoGkaIAgAKE4iBte+YYwAAAABJRU5ErkJggg=="
    }

    Guest {
        id: guest
        x: stage.ox
        y: stage.oy
        width: stage.doc.w
        height: stage.doc.h
        w: stage.doc.w
        h: stage.doc.h
        scale: stage.zoom
        transformOrigin: Item.TopLeft
        enabled: stage.using
    }

    Canvas {
        id: grid
        readonly property real step: stage.doc.gridStep * stage.zoom
        readonly property int every: step >= 7 ? 1 : step * 5 >= 7 ? 5 : 25
        x: stage.ox
        y: stage.oy
        width: stage.doc.w * stage.zoom
        height: stage.doc.h * stage.zoom
        visible: stage.doc.grid && !stage.using && !guest.shown && width < 6000 && height < 6000
        renderStrategy: Canvas.Cooperative
        onStepChanged: requestPaint()
        onVisibleChanged: requestPaint()
        Connections {
            target: Theme
            function onDarkChanged() {
                grid.requestPaint();
            }
        }
        onPaint: {
            const c = getContext("2d");
            c.reset();
            if (!visible || step <= 0)
                return;
            const s = step * every;
            for (let k = 0; k < 2; ++k) {
                c.strokeStyle = Qt.alpha(Theme.dim, k ? 0.26 : 0.11);
                c.lineWidth = 1;
                c.beginPath();
                for (let i = 0; i * s <= width; ++i)
                    if ((i % 5 === 0) === (k === 1)) {
                        c.moveTo(Math.round(i * s) + 0.5, 0);
                        c.lineTo(Math.round(i * s) + 0.5, height);
                    }
                for (let i = 0; i * s <= height; ++i)
                    if ((i % 5 === 0) === (k === 1)) {
                        c.moveTo(0, Math.round(i * s) + 0.5);
                        c.lineTo(width, Math.round(i * s) + 0.5);
                    }
                c.stroke();
            }
        }
    }

    Item {
        id: over
        x: stage.ox
        y: stage.oy
        width: stage.doc.w * stage.zoom
        height: stage.doc.h * stage.zoom

        // with a widget in it what lies outside the shape is veiled; an
        // empty window is filled inside the shape instead
        Outline {
            visible: guest.shown && !stage.doc.shape.none
            contours: stage.doc.shape.contours
            zoom: stage.zoom
            around: ({ w: stage.doc.w, h: stage.doc.h })
            fill: Qt.alpha(Theme.stage, 0.72)
        }
        Outline {
            visible: !guest.shown && !stage.doc.shape.none
            contours: stage.doc.shape.contours
            zoom: stage.zoom
            fill: Theme.accentSoft
        }
        // the window's own rectangle
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.color: Theme.faint
            opacity: 0.7
        }
        // the corners as they were before they were cut or rounded
        Outline {
            visible: !!stage.doc.spec.mods && !stage.using && !stage.doc.shape.none
            contours: stage.doc.shape.sharp
            zoom: stage.zoom
            stroke: Qt.alpha(Theme.accent, 0.55)
            strokeWidth: 1
            dashed: true
        }
        Outline {
            visible: !stage.doc.shape.none
            contours: stage.doc.shape.contours
            zoom: stage.zoom
            stroke: Theme.accent
            strokeWidth: 2
        }
        // parts that make no shape (an error) are still there to be put right
        Repeater {
            model: stage.using || (!stage.doc.shape.none && !stage.doc.sel) ? [] : stage.marks
            Outline {
                required property var modelData
                contours: [modelData.points]
                zoom: stage.zoom
                stroke: modelData.now ? Theme.accent : Theme.error
                strokeWidth: 1
                dashed: !modelData.now
            }
        }

        Repeater {
            model: stage.guides
            Rectangle {
                required property var modelData
                color: Theme.guide
                x: modelData.axis === "x" ? Math.round(modelData.at * stage.zoom) : -2000
                y: modelData.axis === "y" ? Math.round(modelData.at * stage.zoom) : -2000
                width: modelData.axis === "x" ? 1 : 6000
                height: modelData.axis === "y" ? 1 : 6000
            }
        }

        Repeater {
            model: stage.using ? [] : stage.frameHandles
            Rectangle {
                required property var modelData
                readonly property bool hot: stage.isHot(modelData)
                width: modelData.which === "s" ? 26 : modelData.which === "e" ? 5 : 9
                height: modelData.which === "e" ? 26 : modelData.which === "s" ? 5 : 9
                radius: 3
                x: Math.round(modelData.x * stage.zoom + modelData.dx - width / 2)
                y: Math.round(modelData.y * stage.zoom + modelData.dy - height / 2)
                color: hot ? Theme.text : Theme.faint
            }
        }

        Repeater {
            model: stage.handles
            Rectangle {
                id: dot
                required property var modelData
                readonly property bool hot: stage.isHot(modelData)
                readonly property bool now: modelData.kind === "point" && !!stage.doc.sel && stage.doc.sel.item === modelData.item
                readonly property bool mod: modelData.kind === "mod"
                readonly property bool mid: modelData.kind === "mid"
                width: mid ? (hot ? 14 : 7) : hot ? 13 : 11
                height: width
                radius: mod || modelData.kind === "point" || mid ? width / 2 : 2.5
                rotation: 0
                x: modelData.x * stage.zoom - width / 2
                y: modelData.y * stage.zoom - height / 2
                color: mod ? (hot ? Theme.second : Theme.panel) : mid ? (hot ? Theme.accent : Theme.panel) : now || hot ? Theme.accent : Theme.panel
                border.width: mid && !hot ? 1 : 2
                border.color: mod ? Theme.second : Theme.accent
                opacity: mid && !hot ? 0.75 : 1
                Icon {
                    anchors.centerIn: parent
                    visible: dot.mid && dot.hot
                    name: "plus"
                    size: 12
                    color: Theme.inkOnAccent
                }
            }
        }
    }

    // the size, under the window
    Rectangle {
        x: stage.ox + stage.doc.w * stage.zoom / 2 - width / 2
        y: Math.min(stage.height - height - 8, stage.oy + stage.doc.h * stage.zoom + 24)
        width: dims.implicitWidth + 16
        height: 22
        radius: 11
        color: Theme.panel
        border.color: Theme.line
        Label {
            id: dims
            anchors.centerIn: parent
            font.pixelSize: Theme.small
            color: Theme.dim
            text: stage.doc.w + " \u00d7 " + stage.doc.h + (stage.doc.shape.none ? "" : "   " + stage.doc.shape.segments + " segments")
        }
    }
    // what a drag is doing, at the pointer
    Rectangle {
        visible: stage.grabbed !== null && note.text !== ""
        x: Math.min(stage.width - width - 4, area.mouseX + 16)
        y: Math.min(stage.height - height - 4, area.mouseY + 18)
        width: note.implicitWidth + 14
        height: 22
        radius: 5
        color: Theme.dark ? "#e8eaef" : "#23262d"
        Label {
            id: note
            anchors.centerIn: parent
            font.pixelSize: Theme.small
            font.family: Theme.mono
            color: Theme.dark ? "#1c1f26" : "#f3f4f7"
            text: stage.telling
        }
    }

    // outlines of the parts, for the selected one and for those in error
    readonly property var marks: {
        const out = [];
        doc.spec.parts.forEach((p, i) => {
            const now = !!doc.sel && doc.sel.part === i;
            if (!now && !doc.shape.none)
                return;
            if (p.type === "poly")
                out.push({ now: now, points: Model.pointsOf(p, doc.w, doc.h) });
            else
                Model.boxesOf(p, doc.w, doc.h).forEach((b, k) => {
                    if (now && p.type === "rects" && doc.sel.item !== k)
                        return;
                    out.push({ now: now, points: [{ x: b.x, y: b.y }, { x: b.x + b.w, y: b.y }, { x: b.x + b.w, y: b.y + b.h }, { x: b.x, y: b.y + b.h }] });
                });
        });
        return out;
    }

    property var hot: null
    property string telling: ""
    function isHot(h) {
        const a = grabbed && grabbed.handle ? grabbed.handle : hot;
        return !!a && a.kind === h.kind && a.which === h.which && a.item === h.item;
    }
    function shapeOf(h) {
        if (!h)
            return Qt.ArrowCursor;
        switch (h.kind) {
        case "frame":
            return h.which === "e" ? Qt.SizeHorCursor : h.which === "s" ? Qt.SizeVerCursor : Qt.SizeFDiagCursor;
        case "box":
            return h.which === "n" || h.which === "s" ? Qt.SizeVerCursor : h.which === "e" || h.which === "w" ? Qt.SizeHorCursor
                : h.which === "nw" || h.which === "se" ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor;
        case "cross":
            return h.which === "w" ? Qt.SizeHorCursor : Qt.SizeVerCursor;
        case "mid":
            return Qt.PointingHandCursor;
        }
        return Qt.CrossCursor;
    }
    function tell(handle) {
        const p = doc.sel && doc.spec.parts[doc.sel.part];
        if (handle && handle.kind === "frame")
            return doc.w + " x " + doc.h;
        if (handle && handle.kind === "mod")
            return doc.spec.mods.kind + " " + doc.spec.mods[handle.which];
        if (!p || !p.nums.length)
            return "";
        const f = p.nums.map(Spec.formatNum);
        if (p.type === "poly")
            return doc.sel.item >= 0 ? f[doc.sel.item * 2] + " " + f[doc.sel.item * 2 + 1] : "";
        return p.type === "rects" ? f.slice(doc.sel.item * 4, doc.sel.item * 4 + 4).join(",") : f.join(",");
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: !stage.using
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: panning ? Qt.ClosedHandCursor : stage.hot ? stage.shapeOf(stage.hot) : stage.grabbed ? Qt.SizeAllCursor : Qt.ArrowCursor
        property bool panning: false
        property point last

        onPressed: mouse => {
            stage.forceActiveFocus();
            if (mouse.button === Qt.MiddleButton) {
                panning = true;
                last = Qt.point(mouse.x, mouse.y);
                return;
            }
            const doc = stage.doc;
            const x = (mouse.x - stage.ox) / stage.zoom, y = (mouse.y - stage.oy) / stage.zoom;
            let h = stage.handleAt(mouse.x, mouse.y);
            if (mouse.button === Qt.RightButton) {
                // a point under the right button goes
                if (h && h.kind === "point") {
                    doc.select({ part: h.part, item: h.item });
                    doc.removeSelected();
                }
                return;
            }
            const begin = doc.snapshot();
            if (h && h.kind === "mid") {
                doc.preview(Model.addPoint(doc.spec, h.part, h.item, h.x, h.y, doc.w, doc.h));
                h = { kind: "point", part: h.part, item: h.item + 1, x: h.x, y: h.y };
                stage.grabbed = { handle: h, spec: doc.spec, begin: begin, x: x, y: y, moved: true };
                doc.select({ part: h.part, item: h.item });
                return;
            }
            if (h && h.kind === "point")
                doc.select({ part: h.part, item: h.item });
            if (!h) {
                const under = Model.hit(doc.spec, x, y, doc.w, doc.h);
                // a second press on a poly keeps it; elsewhere nothing is held
                doc.select(under);
                if (!under)
                    return;
            }
            stage.grabbed = { handle: h, spec: doc.spec, begin: begin, x: x, y: y, moved: false, w: doc.w, h: doc.h, mx: mouse.x, my: mouse.y };
        }
        onPositionChanged: mouse => {
            if (panning) {
                stage.pan = Qt.point(stage.pan.x + mouse.x - last.x, stage.pan.y + mouse.y - last.y);
                stage.fitted = false;
                last = Qt.point(mouse.x, mouse.y);
                return;
            }
            const g = stage.grabbed;
            if (!g) {
                stage.hot = stage.handleAt(mouse.x, mouse.y);
                return;
            }
            const doc = stage.doc;
            let x = (mouse.x - stage.ox) / stage.zoom, y = (mouse.y - stage.oy) / stage.zoom;
            if (!g.moved && Math.max(Math.abs(x - g.x), Math.abs(y - g.y)) * stage.zoom < 3)
                return;
            g.moved = true;
            const free = mouse.modifiers & Qt.AltModifier;
            if (g.handle && g.handle.kind === "frame") {
                // the window stays centred: it grows to both sides
                const step = doc.grid && !free ? doc.gridStep : 1;
                const to = (v, d) => Math.max(20, Math.round((v + d * 2 / stage.zoom) / step) * step);
                doc.resize(g.handle.which.includes("e") ? to(g.w, mouse.x - g.mx) : doc.w, g.handle.which.includes("s") ? to(g.h, mouse.y - g.my) : doc.h, null);
                stage.telling = stage.tell(g.handle);
                return;
            }
            const opts = {
                lines: doc.snap && !free ? Model.snapLines(g.spec, g.handle && g.handle.kind === "mod" ? null : doc.sel, doc.w, doc.h) : null,
                reach: 6 / stage.zoom, grid: doc.grid && !free ? doc.gridStep : 0
            };
            let r;
            if (g.handle) {
                // a press beside a handle's middle does not make it jump
                x += g.handle.x - g.x;
                y += g.handle.y - g.y;
                if (mouse.modifiers & Qt.ShiftModifier && g.handle.kind === "point") {
                    if (Math.abs(x - g.handle.x) > Math.abs(y - g.handle.y))
                        y = g.handle.y;
                    else
                        x = g.handle.x;
                }
                r = Model.drag(g.spec, g.handle, x, y, doc.w, doc.h, opts);
            } else {
                let dx = x - g.x, dy = y - g.y;
                if (mouse.modifiers & Qt.ShiftModifier) {
                    if (Math.abs(dx) > Math.abs(dy))
                        dy = 0;
                    else
                        dx = 0;
                }
                const whole = doc.spec.parts[doc.sel.part].type === "rects" ? doc.sel : { part: doc.sel.part, item: -1 };
                if (opts.lines)
                    opts.lines = Model.snapLines(g.spec, whole, doc.w, doc.h);
                r = Model.move(g.spec, whole, dx, dy, doc.w, doc.h, opts);
            }
            stage.guides = r.guides;
            doc.preview(r.spec);
            stage.telling = stage.tell(g.handle);
        }
        onReleased: letGo()
        onCanceled: letGo()
        function letGo() {
            panning = false;
            const g = stage.grabbed;
            stage.grabbed = null;
            stage.guides = [];
            stage.telling = "";
            if (!g || !g.moved)
                return;
            if (g.handle && g.handle.kind === "frame")
                stage.doc.spread();
            stage.doc.settle(g.begin);
            Qt.callLater(stage.refit);
        }
        onExited: if (!stage.grabbed)
            stage.hot = null
        onWheel: wheel => {
            if (wheel.modifiers & Qt.ControlModifier)
                stage.zoomBy(Math.pow(1.0015, wheel.angleDelta.y), wheel.x, wheel.y);
            else {
                const d = wheel.pixelDelta.x || wheel.pixelDelta.y ? wheel.pixelDelta : Qt.point(wheel.angleDelta.x / 3, wheel.angleDelta.y / 3);
                const side = wheel.modifiers & Qt.ShiftModifier;
                stage.pan = Qt.point(stage.pan.x + (side ? d.y : d.x), stage.pan.y + (side ? 0 : d.y));
                stage.fitted = false;
            }
        }
    }

    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: drop => {
            if (drop.urls.length)
                stage.asked(decodeURIComponent(String(drop.urls[0]).replace(/^file:\/\//, "")));
        }
    }

    // why there is no shape, or no widget
    Column {
        anchors.top: parent.top
        anchors.topMargin: 14
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8
        Repeater {
            model: [
                { name: "shapeError", text: stage.doc.error ? "The window would stay a rectangle: " + stage.doc.error : stage.doc.spec.off ? "off: this window has no shape" : "", bad: !!stage.doc.error },
                { name: "guestError", text: guest.error, bad: true }
            ]
            Rectangle {
                id: notice
                required property var modelData
                objectName: modelData.name
                visible: modelData.text !== ""
                width: Math.min(stage.width - 60, words.implicitWidth + 50)
                height: words.height + 16
                radius: 9
                color: Theme.panel
                border.color: modelData.bad ? Theme.error : Theme.line
                Icon {
                    x: 12
                    y: 9
                    name: "warn"
                    color: notice.modelData.bad ? Theme.error : Theme.dim
                }
                TextEdit {
                    id: words
                    x: 38
                    y: 8
                    width: Math.min(implicitWidth, stage.width - 110)
                    height: Math.min(implicitHeight, 180)
                    clip: true
                    text: notice.modelData.text
                    color: Theme.text
                    font.pixelSize: Theme.normal
                    wrapMode: TextEdit.Wrap
                    readOnly: true
                    selectByMouse: true
                }
            }
        }
    }
}

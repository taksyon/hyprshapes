// editor/ui/Side.qml
// The side panel: the parts of the shape, the selected one in numbers, the
// corners, the sample window and the widget in it.
import QtQuick
import qs
import qs.controls
import "../js/spec.mjs" as Spec
import "../js/model.mjs" as Model

Rectangle {
    id: side

    required property Doc doc
    required property Stage stage
    required property Popup menu
    signal opening

    readonly property var part: doc.sel ? doc.spec.parts[doc.sel.part] || null : null
    readonly property int at: doc.sel ? doc.sel.part : -1
    readonly property int item: doc.sel ? doc.sel.item : -1
    readonly property var names: ({
        rect: "Whole window", rects: "Rectangles", poly: "Polygon", ellipse: "Ellipse",
        cross: "Cross", hole: "Hole", input: "App's input region"
    })
    readonly property real half: (inner.width - 8) / 2

    color: Theme.panel

    function kinds() {
        return ["rect", "rects", "poly", "ellipse", "cross", "hole", "input"].map(k => ({ key: k, text: names[k], icon: k }));
    }
    function note(p) {
        const n = p.nums.length;
        return p.type === "rects" ? String(n / 4) : p.type === "poly" ? n / 2 + " points" : p.type === "ellipse" && !n ? "window" : "";
    }
    // a menu's answer to the plus button
    function add(kind) {
        const was = doc.spec.parts.length;
        doc.commit(Model.addPart(doc.spec, kind, doc.w, doc.h));
        const n = doc.spec.parts.length;
        if (n > was || doc.spec.parts[n - 1].type === kind)
            doc.select({ part: n - 1, item: kind === "rects" ? 0 : -1 });
    }
    // `how`: the unit and the edge, when they were typed with the number
    function setNum(i, v, how) {
        const as = how ? Model.reanchor(doc.spec, at, i, how, doc.w, doc.h) : doc.spec;
        doc.commit(Model.setValue(as, at, i, v), how ? "" : "num" + at + "." + i);
    }
    function anchorNum(i, how) {
        doc.commit(Model.reanchor(doc.spec, at, i, how, doc.w, doc.h));
    }

    // the shape at every size from smallest to largest and back
    property bool playing: false
    property real phase: 0
    property var before: null
    onPlayingChanged: {
        if (playing) {
            before = { w: doc.w, h: doc.h };
            phase = 0;
        } else if (before) {
            doc.resize(before.w, before.h, null);
            before = null;
        }
    }
    FrameAnimation {
        running: side.playing
        onTriggered: {
            side.phase += frameTime / 5;
            const f = (1 - Math.cos(side.phase * 2 * Math.PI)) / 2;
            // wide first, then high, so both show on their own
            const g = (1 - Math.cos(side.phase * 2 * Math.PI * 0.73)) / 2;
            side.doc.resize(side.doc.minW + (side.doc.maxW - side.doc.minW) * f, side.doc.minH + (side.doc.maxH - side.doc.minH) * g, null);
        }
    }

    Rectangle {
        width: 1
        height: parent.height
        color: Theme.line
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: 1
        contentHeight: inner.height + 28
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: inner
            x: 14
            y: 10
            width: flick.width - 28
            spacing: 6

            // ---- parts ----
            Head {
                text: "Shape"
                Btn {
                    id: plus
                    objectName: "addPart"
                    icon: "plus"
                    flat: true
                    tip: "Add a part"
                    enabled: side.doc.spec.parts.length < Spec.MAX_PARTS
                    onClicked: side.menu.open(plus, side.kinds(), side.add)
                }
            }
            Repeater {
                model: side.doc.spec.parts.length
                Rectangle {
                    id: line
                    required property int index
                    readonly property var one: side.doc.spec.parts[index] || { type: "rect", nums: [] }
                    readonly property bool now: side.at === index
                    objectName: "part" + index
                    width: inner.width
                    height: Theme.row + 2
                    radius: Theme.radius
                    color: now ? Theme.accentSoft : over.containsMouse ? Theme.raised : "transparent"
                    Icon {
                        x: 9
                        anchors.verticalCenter: parent.verticalCenter
                        name: line.one.type
                        color: line.now ? Theme.accent : Theme.dim
                    }
                    Label {
                        x: 34
                        width: parent.width - 34 - 30
                        anchors.verticalCenter: parent.verticalCenter
                        text: side.names[line.one.type] + (side.note(line.one) ? "  <font color=\"" + Theme.dim + "\">" + side.note(line.one) + "</font>" : "")
                        textFormat: Text.StyledText
                    }
                    MouseArea {
                        id: over
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: side.doc.select({ part: line.index, item: line.one.type === "rects" ? 0 : -1 })
                    }
                    Btn {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: (line.now || over.containsMouse) && side.doc.spec.parts.length > 1
                        icon: "close"
                        flat: true
                        tip: "Remove this part"
                        onClicked: side.doc.commit(Model.removePart(side.doc.spec, line.index))
                    }
                }
            }
            Label {
                visible: side.doc.spec.off
                text: "off: no shape. Add a part to give it one."
                color: Theme.dim
                width: parent.width
                wrapMode: Text.Wrap
            }

            // ---- the selected part ----
            Item {
                visible: side.part !== null
                width: parent.width
                height: Theme.row
                Label {
                    text: "Kind"
                    color: Theme.dim
                    height: parent.height
                }
                Btn {
                    id: kind
                    objectName: "kind"
                    anchors.right: parent.right
                    icon: side.part ? side.part.type : ""
                    text: side.part ? side.names[side.part.type] : ""
                    tip: "Turn it into another kind, in the same place"
                    onClicked: side.menu.open(kind, side.kinds(), k => {
                        const was = side.doc.spec.parts.length, at = side.at;
                        side.doc.commit(Model.convert(side.doc.spec, at, k, side.doc.w, side.doc.h));
                        // (a lone part made a hole gets the window before it)
                        side.doc.select({ part: at + side.doc.spec.parts.length - was, item: k === "rects" ? 0 : -1 });
                    })
                }
            }

            // boxes of a rects:
            Flow {
                visible: side.part !== null && side.part.type === "rects"
                width: parent.width
                spacing: 4
                Repeater {
                    model: side.part && side.part.type === "rects" ? side.part.nums.length / 4 : 0
                    Btn {
                        required property int index
                        objectName: "box" + index
                        text: String(index + 1)
                        pad: 8
                        on: side.item === index
                        onClicked: side.doc.select({ part: side.at, item: index })
                    }
                }
                Btn {
                    objectName: "addBox"
                    icon: "plus"
                    tip: "Add a rectangle"
                    onClicked: {
                        const at = side.at;
                        side.doc.commit(Model.addBox(side.doc.spec, at, side.doc.w, side.doc.h));
                        side.doc.select({ part: at, item: side.doc.spec.parts[at].nums.length / 4 - 1 });
                    }
                }
                Btn {
                    icon: "minus"
                    tip: "Remove this rectangle (Delete)"
                    onClicked: side.doc.removeSelected()
                }
            }
            // x, y, w, h of a box; w, h of a cross
            Grid {
                id: boxNums
                readonly property bool cross: side.part !== null && side.part.type === "cross"
                readonly property bool isBox: side.part !== null && ["rects", "hole", "ellipse"].includes(side.part.type) && side.part.nums.length > 0
                readonly property int from: side.part && side.part.type === "rects" ? Math.max(0, side.item) * 4 : 0
                visible: cross || isBox
                width: parent.width
                columns: 1
                rowSpacing: 5
                Repeater {
                    model: boxNums.cross ? ["W", "H"] : boxNums.isBox ? ["X", "Y", "W", "H"] : []
                    NumField {
                        required property int index
                        required property string modelData
                        readonly property int i: boxNums.from + index
                        objectName: "num" + modelData
                        width: inner.width
                        label: modelData
                        axis: index % 2 ? "y" : "x"
                        size: boxNums.cross || index > 1
                        anchor: !boxNums.cross
                        value: side.part && side.part.nums[i] || { v: 0, pct: false, fromEnd: false }
                        onGiven: (v, how) => side.setNum(i, v, how)
                        onAnchored: how => side.anchorNum(i, how)
                    }
                }
            }
            Btn {
                visible: side.part !== null && side.part.type === "ellipse" && !side.part.nums.length
                text: "Give it a box of its own"
                onClicked: {
                    const next = Model.convert(Model.convert(side.doc.spec, side.at, "rects", side.doc.w, side.doc.h), side.at, "ellipse", side.doc.w, side.doc.h);
                    side.doc.commit(next);
                }
            }
            Btn {
                objectName: "asPoly"
                visible: side.part !== null && (side.part.type === "rect" || side.part.type === "rects")
                text: "Shape its corners one by one"
                icon: "poly"
                tip: "Turns it into a polygon, whose points can be moved, cut and rounded each on its own"
                onClicked: {
                    const at = side.at;
                    side.doc.commit(Model.convert(side.doc.spec, at, "poly", side.doc.w, side.doc.h));
                    side.doc.select({ part: at, item: 0 });
                }
            }

            // points of a poly: a long list scrolls by itself, so what is
            // below it stays in reach
            Item {
                visible: side.part !== null && side.part.type === "poly"
                width: parent.width
                height: list.height
                Flickable {
                    id: list
                    width: parent.width
                    height: Math.min(268, points.height)
                    contentHeight: points.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    onContentHeightChanged: Qt.callLater(reveal)
                    // the selected point brought into it, wherever it was picked
                    function reveal() {
                        const one = side.item >= 0 && side.part && side.part.type === "poly" ? rows.itemAt(side.item) : null;
                        if (one)
                            contentY = Math.max(0, Math.min(contentHeight - height, Math.max(one.y + one.height - height, Math.min(contentY, one.y))));
                    }
                    Connections {
                        target: side
                        function onItemChanged() {
                            Qt.callLater(list.reveal);
                        }
                    }
                    Column {
                        id: points
                        width: parent.width
                        spacing: 4
                        Repeater {
                            id: rows
                            model: side.part && side.part.type === "poly" ? side.part.nums.length / 2 : 0
                            Rectangle {
                                id: point
                                required property int index
                                readonly property bool now: side.item === index
                                readonly property var px: side.part && side.part.nums[index * 2] || { v: 0, pct: false, fromEnd: false }
                                readonly property var py: side.part && side.part.nums[index * 2 + 1] || { v: 0, pct: false, fromEnd: false }
                                objectName: "point" + index
                                width: inner.width
                                height: now ? open.height + 12 : 24
                                radius: Theme.radius
                                color: now ? Theme.raised : pick.containsMouse ? Theme.raised : "transparent"

                                MouseArea {
                                    id: pick
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: side.doc.select({ part: side.at, item: point.index })
                                }
                                Label {
                                    x: 8
                                    height: 24
                                    visible: !point.now
                                    text: String(point.index + 1)
                                    color: Theme.faint
                                    font.pixelSize: Theme.small
                                }
                                Label {
                                    x: 34
                                    height: 24
                                    visible: !point.now
                                    font.family: Theme.mono
                                    font.pixelSize: Theme.small + 1
                                    color: Theme.dim
                                    text: Spec.formatNum(point.px) + "  " + Spec.formatNum(point.py)
                                }
                                Loader {
                                    id: open
                                    active: point.now
                                    x: 6
                                    y: 6
                                    width: parent.width - 12
                                    sourceComponent: Column {
                                        spacing: 5
                                        Item {
                                            width: parent.width
                                            height: 24
                                            Label {
                                                x: 2
                                                height: 24
                                                text: "Point " + (point.index + 1)
                                            }
                                            Row {
                                                anchors.right: parent.right
                                                spacing: 4
                                                Btn {
                                                    height: 24
                                                    icon: "plus"
                                                    flat: true
                                                    tip: "Add a point after this one"
                                                    onClicked: {
                                                        const pts = Model.pointsOf(side.part, side.doc.w, side.doc.h), a = pts[point.index], b = pts[(point.index + 1) % pts.length];
                                                        const at = side.at, i = point.index;
                                                        side.doc.commit(Model.addPoint(side.doc.spec, at, i, (a.x + b.x) / 2, (a.y + b.y) / 2, side.doc.w, side.doc.h));
                                                        side.doc.select({ part: at, item: i + 1 });
                                                    }
                                                }
                                                Btn {
                                                    height: 24
                                                    icon: "minus"
                                                    flat: true
                                                    enabled: side.part !== null && side.part.nums.length > 6
                                                    tip: "Remove this point (Delete)"
                                                    onClicked: side.doc.removeSelected()
                                                }
                                            }
                                        }
                                        NumField {
                                            objectName: "pointX"
                                            width: parent.width
                                            label: "X"
                                            value: point.px
                                            onGiven: (v, how) => side.setNum(point.index * 2, v, how)
                                            onAnchored: how => side.anchorNum(point.index * 2, how)
                                        }
                                        NumField {
                                            objectName: "pointY"
                                            width: parent.width
                                            label: "Y"
                                            axis: "y"
                                            value: point.py
                                            onGiven: (v, how) => side.setNum(point.index * 2 + 1, v, how)
                                            onAnchored: how => side.anchorNum(point.index * 2 + 1, how)
                                        }
                                        Row {
                                            spacing: 4
                                            NumField {
                                                objectName: "bakeBy"
                                                width: 74
                                                plain: true
                                                value: ({ v: side.bake })
                                                onGiven: v => side.bake = v
                                            }
                                            Btn {
                                                objectName: "bakeCut"
                                                text: "Cut"
                                                tip: "Cut this corner alone: it becomes two points"
                                                onClicked: side.bakeIt("cut")
                                            }
                                            Btn {
                                                objectName: "bakeRound"
                                                text: "Round"
                                                tip: "Round this corner alone: it becomes the points of an arc"
                                                onClicked: side.bakeIt("round")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                ScrollMark {
                    view: list
                }
            }

            // the app's input region
            Column {
                visible: side.part !== null && side.part.type === "input"
                width: parent.width
                spacing: 5
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    color: Theme.dim
                    text: side.doc.guestRegion !== null ? "Taken from the loaded widget's mask." : "The app sets it while it runs. To try the shape here, a region as boxes X,Y,W,H;..."
                }
                Field {
                    objectName: "region"
                    visible: side.doc.guestRegion === null
                    width: parent.width
                    mono: true
                    value: side.doc.regionText
                    bad: side.doc.regionText !== "" && Model.regionFrom(side.doc.regionText, 100, 100) === null
                    onEdited: t => side.doc.regionText = t
                }
            }

            // ---- corners ----
            Head {
                text: "Corners"
            }
            Segments {
                objectName: "mods"
                width: parent.width
                value: side.doc.spec.mods ? side.doc.spec.mods.kind : "none"
                options: [{ key: "none", text: "Sharp" }, { key: "cut", text: "Cut" }, { key: "round", text: "Round" }]
                onPicked: k => {
                    const m = side.doc.spec.mods || side.lastMods;
                    side.lastMods = m;
                    side.doc.commit(Model.setMods(side.doc.spec, k, m.convex, m.concave));
                }
            }
            Row {
                visible: !!side.doc.spec.mods
                spacing: 8
                Repeater {
                    model: ["convex", "concave"]
                    Column {
                        required property string modelData
                        spacing: 2
                        Label {
                            text: parent.modelData === "convex" ? "Outer corners" : "Inner corners"
                            color: Theme.dim
                            font.pixelSize: Theme.small
                        }
                        NumField {
                            objectName: parent.modelData
                            width: side.half
                            plain: true
                            value: ({ v: side.doc.spec.mods ? side.doc.spec.mods[parent.modelData] : 0 })
                            onGiven: v => {
                                const m = Object.assign({}, side.doc.spec.mods);
                                m[parent.modelData] = v;
                                side.doc.commit(Model.setMods(side.doc.spec, m.kind, m.convex, m.concave), parent.modelData);
                            }
                        }
                    }
                }
            }
            Check {
                width: parent.width
                text: "Border and shadow along it"
                on: !side.doc.spec.nodraw
                onToggled: {
                    const s = Model.clone(side.doc.spec);
                    s.nodraw = !s.nodraw;
                    if (!s.off)
                        side.doc.commit(s);
                }
            }

            // ---- sample window ----
            Head {
                text: "Sample window"
                Btn {
                    objectName: "play"
                    icon: side.playing ? "stop" : "play"
                    flat: true
                    on: side.playing
                    tip: side.playing ? "Stop, and back to its size" : "Run it through its sizes, smallest to largest"
                    onClicked: side.playing = !side.playing
                }
            }
            Repeater {
                model: [
                    { key: "now", text: "Size", w: "w", h: "h" },
                    { key: "min", text: "Smallest", w: "minW", h: "minH" },
                    { key: "max", text: "Largest", w: "maxW", h: "maxH" }
                ]
                Row {
                    id: sizes
                    required property var modelData
                    spacing: 6
                    Btn {
                        objectName: "go." + sizes.modelData.key
                        width: 68
                        text: sizes.modelData.text
                        flat: sizes.modelData.key === "now"
                        enabled: sizes.modelData.key !== "now"
                        tip: sizes.modelData.key === "now" ? "" : "Try the window at this size"
                        opacity: 1
                        onClicked: side.doc.resize(side.doc[sizes.modelData.w], side.doc[sizes.modelData.h], "try")
                    }
                    Repeater {
                        model: [sizes.modelData.w, sizes.modelData.h]
                        NumField {
                            required property string modelData
                            objectName: "size." + modelData
                            width: (inner.width - 80) / 2
                            plain: true
                            value: ({ v: side.doc[modelData] })
                            onGiven: v => {
                                v = Math.max(1, Math.min(8192, Math.round(v)));
                                if (modelData === "w")
                                    side.doc.resize(v, side.doc.h, "size");
                                else if (modelData === "h")
                                    side.doc.resize(side.doc.w, v, "size");
                                else
                                    side.doc[modelData] = v;
                            }
                        }
                    }
                }
            }
            Repeater {
                model: side.doc.troubles.slice(0, 3)
                Label {
                    required property var modelData
                    width: inner.width
                    wrapMode: Text.Wrap
                    color: Theme.error
                    font.pixelSize: Theme.small + 1
                    text: "No shape at " + modelData.w + " \u00d7 " + modelData.h + ": " + modelData.error
                }
            }

            // ---- widget ----
            Head {
                text: "Widget inside"
                Btn {
                    visible: side.stage.guest.kind !== ""
                    icon: "reload"
                    flat: true
                    tip: "Load it again (it also does so when a file changes)"
                    onClicked: side.stage.guest.reload()
                }
                Btn {
                    objectName: "unload"
                    visible: side.stage.guest.kind !== ""
                    icon: "close"
                    flat: true
                    tip: "Take it out"
                    onClicked: side.stage.guest.clear()
                }
            }
            Label {
                visible: side.stage.guest.kind === ""
                width: parent.width
                wrapMode: Text.Wrap
                color: Theme.dim
                text: "Load a Quickshell or QtQuick file, or a picture, to see what you are shaping around."
            }
            Btn {
                visible: side.stage.guest.kind === ""
                text: "Open a widget"
                icon: "file"
                onClicked: side.opening()
            }
            Label {
                visible: side.stage.guest.kind !== ""
                width: parent.width
                text: side.stage.guest.path.split("/").slice(-2).join("/") + (side.stage.guest.busy ? "  loading" : side.stage.guest.error ? "  has an error" : "")
                color: side.stage.guest.error ? Theme.error : Theme.dim
                elide: Text.ElideLeft
            }
            Flow {
                visible: side.stage.guest.windows.length > 1
                width: parent.width
                spacing: 4
                Repeater {
                    model: side.stage.guest.windows.length
                    Btn {
                        required property int index
                        text: "Window " + (index + 1)
                        on: side.stage.guest.current === index
                        onClicked: side.stage.guest.pick(index)
                    }
                }
            }
            Check {
                visible: side.stage.guest.kind === "qml" && side.stage.guest.shown
                objectName: "use"
                width: parent.width
                text: "Pointer goes to the widget"
                on: side.stage.using
                onToggled: side.stage.using = !side.stage.using
            }
        }
    }

    ScrollMark {
        view: flick
    }

    property real bake: 16
    property var lastMods: ({ kind: "cut", convex: 14, concave: 0 })
    function bakeIt(how) {
        const at = side.at, i = side.item;
        side.doc.commit(Model.bakeCorner(side.doc.spec, at, i, how, side.bake, side.doc.w, side.doc.h, Spec.FLATNESS / side.doc.scale));
        side.doc.select({ part: at, item: i });
    }
}

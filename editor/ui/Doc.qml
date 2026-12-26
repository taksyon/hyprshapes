// editor/ui/Doc.qml
// The spec being edited, the sample window it is tried on, and their
// history. Everything that changes either goes through commit(), setText()
// or resize(), so it can be undone.
import QtQuick
import "../js/spec.mjs" as Spec
import "../js/model.mjs" as Model

QtObject {
    id: doc

    property var spec: Spec.parse("rect cut:14").spec
    property string text: "rect cut:14"
    // why the text last typed is no spec; the shape shown is the one before it
    property string parseError: ""

    // {part, item}, or null: item is a box of a rects: or a point of a poly:
    property var sel: null

    property int w: 420
    property int h: 300
    property int minW: 200
    property int minH: 140
    property int maxW: 900
    property int maxH: 640
    property real scale: 1

    // what stands in for the app's input region while no loaded widget sets one
    property string regionText: "0,40,-0,-0;24,0,150,40"
    property var guestRegion: null
    readonly property var region: regionAt(w, h)

    readonly property var shape: Spec.resolve(spec, w, h, region, Spec.FLATNESS / scale)
    // (the text's own limits too: a spec can be edited past them)
    readonly property string error: spec.off ? "" : Spec.parse(text).error || shape.error
    // the sizes from smallest to largest at which there is no shape
    readonly property var troubles: spec.off ? [] : Model.sweep(spec, { w: minW, h: minH }, { w: maxW, h: maxH }, regionAt, Spec.FLATNESS / scale)

    // snapping
    property bool snap: true
    property bool grid: true
    property int gridStep: 4

    property var past: []
    property var future: []
    readonly property bool canUndo: past.length > 0
    readonly property bool canRedo: future.length > 0
    property string lastKey: ""
    property double lastAt: 0

    signal replaced

    function regionAt(rw, rh) {
        if (!Spec.usesInput(spec))
            return null;
        return guestRegion !== null ? guestRegion : regionText.trim() ? Model.regionFrom(regionText, rw, rh) : null;
    }

    function snapshot() {
        return { spec: spec, text: text, w: w, h: h, sel: sel };
    }
    // edits with the same key close together are one step back
    function remember(key) {
        const now = Date.now();
        if (key && key === lastKey && now - lastAt < 1000 && past.length) {
            lastAt = now;
            return;
        }
        past = past.concat([snapshot()]).slice(-300);
        future = [];
        lastKey = key || "";
        lastAt = now;
    }
    function restore(s) {
        spec = s.spec;
        text = s.text;
        w = s.w;
        h = s.h;
        parseError = "";
        select(s.sel);
        lastKey = "";
    }
    function undo() {
        if (!canUndo)
            return;
        const s = past[past.length - 1];
        future = future.concat([snapshot()]);
        past = past.slice(0, -1);
        restore(s);
    }
    function redo() {
        if (!canRedo)
            return;
        const s = future[future.length - 1];
        past = past.concat([snapshot()]);
        future = future.slice(0, -1);
        restore(s);
    }

    function commit(next, key) {
        const t = Spec.format(next);
        if (t === text && !parseError)
            return;
        remember(key);
        spec = next;
        text = t;
        parseError = "";
        select(sel);
    }
    // a drag: `begin` is the snapshot it started from, put in the history once
    function preview(next) {
        spec = next;
        text = Spec.format(next);
        parseError = "";
    }
    function settle(begin) {
        if (begin.text === text && begin.w === w && begin.h === h)
            return;
        past = past.concat([begin]).slice(-300);
        future = [];
        lastKey = "";
    }

    function setText(t, key) {
        if (t === text && !parseError)
            return true;
        const p = Spec.parse(t);
        parseError = p.error;
        if (p.error)
            return false;
        remember(key);
        spec = p.spec;
        text = t.trim();
        select(sel);
        return true;
    }
    // another shape altogether: a preset, a pasted spec
    function replace(t, nw, nh) {
        const p = Spec.parse(t);
        if (p.error) {
            parseError = p.error;
            return false;
        }
        remember("");
        spec = p.spec;
        text = t.trim();
        parseError = "";
        if (nw > 0 && nh > 0) {
            w = nw;
            h = nh;
            spread();
        }
        select(p.spec.parts.length === 1 ? { part: 0, item: p.spec.parts[0].type === "rects" ? 0 : -1 } : null);
        replaced();
        return true;
    }

    // the smallest and largest size kept round the present one
    function spread() {
        minW = Math.min(minW, w);
        minH = Math.min(minH, h);
        maxW = Math.max(maxW, w);
        maxH = Math.max(maxH, h);
    }
    function resize(nw, nh, key) {
        nw = Math.max(1, Math.min(8192, Math.round(nw)));
        nh = Math.max(1, Math.min(8192, Math.round(nh)));
        if (nw === w && nh === h)
            return;
        if (key !== null)
            remember(key);
        w = nw;
        h = nh;
    }

    function select(s) {
        const p = s && spec.parts[s.part];
        if (!p) {
            sel = null;
            return;
        }
        const n = p.type === "rects" ? p.nums.length / 4 : p.type === "poly" ? p.nums.length / 2 : 0;
        const item = n === 0 ? -1 : p.type === "rects" ? Math.max(0, Math.min(n - 1, s.item)) : s.item < n ? s.item : -1;
        if (!sel || sel.part !== s.part || sel.item !== item)
            sel = { part: s.part, item: item };
    }

    function removeSelected() {
        if (!sel)
            return;
        const p = spec.parts[sel.part];
        if (p.type === "poly" && sel.item >= 0) {
            if (p.nums.length > 6)
                commit(Model.removePoint(spec, sel.part, sel.item));
        } else if (p.type === "rects")
            commit(Model.removeBox(spec, sel.part, sel.item));
        else
            commit(Model.removePart(spec, sel.part));
    }
    function nudge(dx, dy) {
        if (!sel)
            return;
        const p = spec.parts[sel.part];
        const free = { lines: null, reach: 0, grid: 0 };
        if (p.type === "poly" && sel.item >= 0) {
            const at = Model.pointsOf(p, w, h)[sel.item];
            commit(Model.drag(spec, { kind: "point", part: sel.part, item: sel.item }, at.x + dx, at.y + dy, w, h, free).spec, "nudge");
        } else
            commit(Model.move(spec, sel, dx, dy, w, h, free).spec, "nudge");
    }
}

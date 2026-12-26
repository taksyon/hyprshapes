// editor/ui/Guest.qml
// The widget under the outline: a .qml file loaded into this editor, or a
// picture. An Item is shown as it is; of a Quickshell window (at the root,
// or inside a ShellRoot) the contentItem is taken into `holder` and the
// window itself is never shown (shim/). guest/mirror.sh makes the copy it
// is loaded from. A file is loaded only by load().
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: guest

    // what the user picked; "" for none
    property string path: ""
    property string kind: "" // "qml" or "image"
    property string error: ""
    property bool busy: false
    property var windows: []
    property int current: 0
    property int loads: 0

    // the sample window's size, which the widget follows
    property int w: 0
    property int h: 0

    readonly property bool shown: kind === "image" ? picture.status === Image.Ready : !!item
    readonly property var win: windows.length ? windows[Math.min(current, windows.length - 1)] : null
    property Item item: null
    property color back: "transparent"
    // the app's input region, from the window's mask; null when it sets none
    property var region: null

    // the size (and its limits, 0 for none) the widget itself asks for
    signal sized(int w, int h, int minW, int minH, int maxW, int maxH)

    property QtObject root: null
    property var shims: null
    property int turn: 0
    property bool first: false
    readonly property string home: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hyprshapes-editor"
    readonly property string shimDir: Quickshell.shellPath("shim")

    clip: true

    function isPicture(p) {
        return /\.(png|jpe?g|webp|svg|gif|bmp)$/i.test(p);
    }
    function load(p) {
        clear();
        path = p;
        first = true;
        kind = isPicture(p) ? "image" : "qml";
        if (kind === "image")
            picture.source = "file://" + p.split("/").map(encodeURIComponent).join("/");
        else
            reload();
    }
    function reload() {
        if (kind !== "qml") {
            if (kind === "image") {
                const s = picture.source;
                picture.source = "";
                picture.source = s;
            }
            return;
        }
        busy = true;
        if (mirror.running) {
            mirror.again = true;
            return;
        }
        mirror.dest = home + "/" + Quickshell.processId + "/" + (++turn);
        mirror.exec(["sh", Quickshell.shellPath("guest/mirror.sh"), path, mirror.dest, shimDir]);
    }
    function clear() {
        drop();
        path = "";
        kind = "";
        error = "";
        busy = false;
        picture.source = "";
        watched.model = [];
    }
    function drop() {
        const old = root;
        item = null;
        region = null;
        windows = [];
        current = 0;
        root = null;
        if (old)
            old.destroy();
        if (shims)
            shims.guests.windows = [];
    }

    // the name of the file's outermost type
    function rootType(text) {
        const bare = text.replace(/\/\*[\s\S]*?\*\//g, "").replace(/(^|\s)\/\/.*$/gm, "$1").replace(/^\s*(import|pragma)\s.*$/gm, "");
        const m = /([A-Za-z_][\w.]*)\s*\{/.exec(bare);
        return m ? m[1] : "";
    }
    function plain(message) {
        // the copy's paths back to the user's own
        return message.split("file://" + mirror.dest).join("").split(mirror.dest).join("").trim();
    }
    function make() {
        drop();
        error = "";
        if (!shims)
            shims = Qt.createQmlObject("import QtQml; import \"file://" + shimDir + "\"; QtObject { property var guests: Guests }", guest);
        shims.guests.windows = [];
        const c = Qt.createComponent("file://" + (mirror.dest + path).split("/").map(encodeURIComponent).join("/"), Component.PreferSynchronous);
        if (c.status !== Component.Ready) {
            error = plain(c.errorString()) || "the file could not be read";
            return;
        }
        // a QtQuick Window would show itself: made hidden
        const type = rootType(mirror.source);
        const made = c.createObject(holder, /(^|\.)(Window|ApplicationWindow)$/.test(type) ? { visible: false } : {});
        if (!made) {
            error = plain(c.errorString()) || "the file could not be made into anything";
            return;
        }
        ++loads;
        root = made;
        if (made instanceof Item) {
            const iw = made.implicitWidth || made.width, ih = made.implicitHeight || made.height;
            take(made, "transparent");
            hint(iw, ih, null);
            return;
        }
        if (shims.guests.windows.length)
            windows = shims.guests.windows;
        else if (made.contentItem !== undefined)
            windows = [made];
        else {
            // (late() goes on from here if one comes after all)
            error = "This file makes a " + (type || "thing") + " with no window in it, so there is nothing to show under the outline. Load the file of the window or of the Item itself, or a picture of the widget instead.";
            return;
        }
        pick(0);
    }
    // Windows may come and go while it runs (a LazyLoader, a list of screens):
    // the one shown stays as long as it is there.
    function late() {
        if (!root || root instanceof Item)
            return;
        const now = shims.guests.windows, was = win;
        if (!now.length)
            return;
        const at = now.indexOf(was);
        windows = now;
        if (at >= 0)
            current = at;
        else {
            error = "";
            pick(0);
        }
    }
    Connections {
        target: guest.shims ? guest.shims.guests : null
        function onWindowsChanged() {
            Qt.callLater(guest.late);
        }
    }
    function pick(i) {
        current = i;
        const win = windows[i];
        const iw = win.implicitWidth || win.width, ih = win.implicitHeight || win.height;
        take(win.contentItem, win.color);
        region = Qt.binding(() => guest.regionOf(win.mask));
        hint(iw, ih, win);
    }
    function take(what, color) {
        if (item && item !== what)
            item.parent = null;
        item = what;
        back = color;
        what.parent = holder;
        what.x = 0;
        what.y = 0;
        fit();
    }
    // the widget at the sample window's size
    function fit() {
        if (!item || !(w > 0 && h > 0))
            return;
        if (win) {
            // a hidden Quickshell window is as large as its implicit size
            if (win.implicitWidth !== undefined) {
                win.implicitWidth = w;
                win.implicitHeight = h;
            } else {
                win.width = w;
                win.height = h;
            }
        }
        item.width = w;
        item.height = h;
    }
    function hint(iw, ih, win) {
        if (first && iw > 0 && ih > 0) {
            const lo = win && win.minimumSize, hi = win && win.maximumSize;
            const some = v => v > 0 && v < 16384 ? v : 0;
            sized(iw, ih, lo ? some(lo.width) : 0, lo ? some(lo.height) : 0, hi ? some(hi.width) : 0, hi ? some(hi.height) : 0);
        }
        first = false;
        fit();
    }
    onWChanged: Qt.callLater(fit)
    onHChanged: Qt.callLater(fit)

    // a Quickshell Region as boxes in px. Rounded and elliptic regions count
    // as their boxes.
    function regionOf(mask) {
        if (!mask)
            return null;
        const list = [];
        const walk = r => {
            let b = { x: r.x, y: r.y, w: r.width, h: r.height };
            if (r.item) {
                // read, so the region follows them
                const seen = [r.item.x, r.item.y, r.item.width, r.item.height];
                const p = r.item.mapToItem(guest.item, 0, 0);
                b = { x: Math.round(p.x), y: Math.round(p.y), w: Math.round(seen[2]), h: Math.round(seen[3]) };
            }
            if (b.w > 0 && b.h > 0 && r.intersection === Intersection.Combine)
                list.push(b);
            for (let i = 0; r.regions && i < r.regions.length; ++i)
                walk(r.regions[i]);
        };
        walk(mask);
        return list;
    }

    Rectangle {
        anchors.fill: parent
        color: guest.back
        visible: guest.item !== null
    }
    Item {
        id: holder
        anchors.fill: parent
    }
    Image {
        id: picture
        anchors.fill: parent
        cache: false
        asynchronous: true
        onStatusChanged: {
            if (status === Image.Error)
                guest.error = "The picture could not be read.";
            else if (status === Image.Ready) {
                guest.error = "";
                if (guest.first)
                    guest.hint(sourceSize.width, sourceSize.height, null);
            }
        }
    }

    Process {
        id: mirror
        property string dest
        property string source
        property bool again: false
        property string last: ""
        stdout: StdioCollector {
            id: made
        }
        stderr: StdioCollector {
            id: said
        }
        onExited: code => {
            if (guest.kind !== "qml") {
                guest.busy = false;
                return;
            }
            if (again) {
                again = false;
                Qt.callLater(guest.reload);
                return;
            }
            Qt.callLater(() => {
                guest.busy = false;
                if (code !== 0) {
                    guest.drop();
                    guest.error = (code === 3 ? "" : "The file could not be copied to load it: ") + said.text.trim();
                    return;
                }
                const files = made.text.trim().split("\n").slice(1);
                watched.model = files.concat(files.includes(guest.path) ? [] : [guest.path]).slice(0, 300);
                reader.path = "";
                reader.path = guest.path;
                mirror.source = reader.text();
                try {
                    guest.make();
                } catch (e) {
                    guest.error = guest.plain(String(e.message || e));
                }
                if (mirror.last)
                    Quickshell.execDetached(["rm", "-rf", "--", mirror.last]);
                mirror.last = mirror.dest;
            });
        }
    }
    FileView {
        id: reader
        blockAllReads: true
        printErrors: false
    }

    // the file, and every other .qml of its tree
    Instantiator {
        id: watched
        model: []
        delegate: FileView {
            required property string modelData
            path: modelData
            preload: false
            watchChanges: true
            printErrors: false
            onFileChanged: settle.restart()
        }
    }
    FileView {
        path: guest.kind === "image" ? guest.path : ""
        preload: false
        watchChanges: true
        printErrors: false
        onFileChanged: settle.restart()
    }
    Timer {
        id: settle
        interval: 150
        onTriggered: guest.reload()
    }

    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", "--", home + "/" + Quickshell.processId])
}

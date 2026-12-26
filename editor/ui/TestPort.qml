// editor/ui/TestPort.qml
// For the tests alone (HYPRSHAPES_EDITOR_TEST set): what the editor has and
// where its parts are on screen, by `quickshell ipc call editor ...`. It
// only reads; the tests press and type like a user.
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Scope {
    id: port

    required property var doc
    required property var stage
    required property var specs
    required property var panel
    required property var live
    required property var top

    function find(item, name) {
        if (item.objectName === name && item.visible)
            return item;
        for (let i = 0; i < item.children.length; ++i) {
            const f = find(item.children[i], name);
            if (f)
                return f;
        }
        return null;
    }

    IpcHandler {
        target: "editor"

        function state(): string {
            const g = port.stage.guest;
            return JSON.stringify({
                text: port.doc.text, parseError: port.doc.parseError, error: port.doc.error, w: port.doc.w, h: port.doc.h, sel: port.doc.sel, past: port.doc.past.length, future: port.doc.future.length,
                minW: port.doc.minW, maxW: port.doc.maxW, troubles: port.doc.troubles, segments: port.doc.shape.segments, region: port.doc.region,
                lua: port.specs.lua, zoom: port.stage.zoom, playing: port.panel.playing, dark: Theme.dark, using: port.stage.using,
                origin: [port.stage.mapToItem(null, port.stage.ox, port.stage.oy).x, port.stage.mapToItem(null, port.stage.ox, port.stage.oy).y],
                guest: { path: g.path, kind: g.kind, shown: g.shown, error: g.error, busy: g.busy, loads: g.loads, windows: g.windows.length, width: g.item ? g.item.width : 0, height: g.item ? g.item.height : 0 },
                tryit: { on: port.live.on, error: port.live.error, title: port.live.title }
            });
        }
        // where a handle is in the window: "point 2", "box se", "mod convex", "frame e"
        function handle(what: string): string {
            const [kind, id] = what.split(" ");
            for (const h of port.stage.frameHandles.concat(port.stage.handles))
                if (h.kind === kind && (String(h.which) === id || String(h.item) === id)) {
                    const p = port.stage.mapToItem(null, port.stage.ox + h.x * port.stage.zoom + (h.dx || 0), port.stage.oy + h.y * port.stage.zoom + (h.dy || 0));
                    return p.x + " " + p.y;
                }
            return "none";
        }
        // the middle of a control, by objectName
        function spot(name: string): string {
            const f = port.find(port.top, name);
            if (!f)
                return "none";
            const p = f.mapToItem(null, f.width / 2, f.height / 2);
            return p.x + " " + p.y;
        }
        function text(name: string): string {
            const f = port.find(port.top, name);
            return f && f.text !== undefined ? f.text : "none";
        }
    }
}

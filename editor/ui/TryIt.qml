// editor/ui/TryIt.qml
// "Try it": a real window of the editor's own, given the shape by the plugin
// that is running. Everything goes through `hyprctl eval`, only while it is
// on, and only to the window with this title. The one rule it adds (which
// hides Hyprland's rectangular border there) is switched off with it.
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../js/model.mjs" as Model

Scope {
    id: tryit

    required property Doc doc
    property bool on: false
    property string error: ""
    readonly property string title: "hyprshapes-editor preview " + Quickshell.processId
    readonly property string selector: Model.luaString("title:" + Model.pattern(title))
    signal failed(string why)

    function toggle() {
        if (on)
            stop();
        else
            start();
    }
    function start() {
        error = "";
        if (!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")) {
            failed("\"Try it\" needs Hyprland with the hyprshapes plugin; this is not a Hyprland session.");
            return;
        }
        run("start", "assert(hl.plugin.hyprshapes and hl.plugin.hyprshapes.version() == 1, 'no plugin') "
            + "if hyprshapes_editor_rule then hyprshapes_editor_rule:set_enabled(false) end "
            + "hyprshapes_editor_rule = hl.window_rule({ match = { title = " + Model.luaString(Model.pattern(title)) + " }, float = true, rounding = 0, border_color = 'rgba(00000000) rgba(00000000)', no_shadow = true })");
    }
    function stop() {
        if (!on)
            return;
        on = false;
        win.visible = false;
        Quickshell.execDetached(["hyprctl", "eval", "if hyprshapes_editor_rule then hyprshapes_editor_rule:set_enabled(false); hyprshapes_editor_rule = nil end"]);
    }
    function apply() {
        if (on && win.backingWindowVisible)
            run("set", "local ok, e = hl.plugin.hyprshapes.set(" + selector + ", " + Model.luaString(doc.text) + ") if not ok then error(tostring(e)) end");
    }
    property var next: null
    function run(what, lua) {
        if (ctl.running) {
            next = { what: what, lua: lua };
            return;
        }
        ctl.what = what;
        ctl.exec(["hyprctl", "eval", lua]);
    }

    Process {
        id: ctl
        property string what
        property int tries: 0
        stdout: StdioCollector {
            id: said
        }
        // not onExited: the text may still be on its way then
        onExited: code => Qt.callLater(() => {
            const text = said.text.trim();
            const good = code === 0 && text === "ok";
            if (ctl.what === "start") {
                if (good) {
                    tryit.on = true;
                    win.visible = true;
                } else
                    tryit.failed(/no plugin|nil value|index/.test(text) ? "The hyprshapes plugin is not loaded in this Hyprland." : "hyprctl: " + (text || "it could not be run"));
            } else if (tryit.on) {
                // the window may not be mapped yet
                if (!good && /no such window/.test(text) && ++ctl.tries < 20)
                    again.restart();
                else {
                    ctl.tries = 0;
                    tryit.error = good ? "" : text;
                }
            }
            const n = tryit.next;
            tryit.next = null;
            if (n)
                tryit.run(n.what, n.lua);
        })
    }
    Timer {
        id: again
        interval: 100
        onTriggered: tryit.apply()
    }
    Timer {
        id: reopen
        interval: 350
        // Hyprland keeps a window's size: another one means a new window
        onTriggered: if (tryit.on) {
            win.visible = false;
            win.visible = true;
        }
    }
    Connections {
        target: tryit.doc
        enabled: tryit.on
        function onTextChanged() {
            tryit.apply();
        }
        function onWChanged() {
            reopen.restart();
        }
        function onHChanged() {
            reopen.restart();
        }
    }

    FloatingWindow {
        id: win
        visible: false
        title: tryit.title
        color: "transparent"
        implicitWidth: tryit.doc.w
        implicitHeight: tryit.doc.h
        // a fixed size also makes it float
        minimumSize: Qt.size(tryit.doc.w, tryit.doc.h)
        maximumSize: Qt.size(tryit.doc.w, tryit.doc.h)
        onBackingWindowVisibleChanged: if (backingWindowVisible)
            again.restart()
        onClosed: tryit.stop()

        Outline {
            anchors.fill: parent
            contours: tryit.doc.shape.contours
            fill: Theme.panel
        }
        Text {
            anchors.centerIn: parent
            width: parent.width / 2
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: Theme.dim
            text: tryit.error || "Drawn by hyprshapes"
        }
    }
    Component.onDestruction: stop()
}

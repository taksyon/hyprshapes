//@ pragma AppId org.hyprshapes.editor
// editor/shell.qml
// hyprshapes-editor: draws the outline of a window, sees how it follows the
// window's size, and gives the spec or the Lua rule for it. Runs on its own;
// the plugin is needed only for "Try it". Start it with ./hyprshapes-editor,
// which hands its arguments over in the HYPRSHAPES_EDITOR_* variables.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.controls
import qs.ui
import "js/spec.mjs" as Spec
import "js/model.mjs" as Model

ShellRoot {
    id: root

    readonly property bool testing: !!Quickshell.env("HYPRSHAPES_EDITOR_TEST")
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"

    settings.watchFiles: testing

    function copy(text, what) {
        Quickshell.clipboardText = text;
        toast.say(what);
    }
    // what is in the clipboard becomes the shape, if it is one
    function paste() {
        const text = Model.specFromPaste(Quickshell.clipboardText);
        const p = Spec.parse(text);
        if (p.error)
            toast.say("The clipboard has no spec: " + p.error, true);
        else {
            work.replace(text);
            toast.say("Spec pasted");
        }
    }
    function start() {
        const spec = Quickshell.env("HYPRSHAPES_EDITOR_SPEC"), size = /^(\d+)x(\d+)$/.exec(Quickshell.env("HYPRSHAPES_EDITOR_SIZE") || "");
        let old = null;
        try {
            old = JSON.parse(session.text());
        } catch (e) {
            // none, or not ours: start afresh
        }
        if (old) {
            Theme.choice = old.theme || "";
            work.grid = old.grid !== false;
            work.snap = old.snap !== false;
            work.gridStep = old.gridStep || 4;
            bar.name = old.name || bar.name;
            bar.field = old.field === "title" ? "title" : "class";
            open.path = old.widget || "";
            save.path = old.saved || "";
            for (const k of ["minW", "minH", "maxW", "maxH"])
                if (old[k] > 0)
                    work[k] = old[k];
            if (!spec)
                work.replace(old.spec || "", old.w, old.h);
        }
        const wrong = spec ? Spec.parse(Model.specFromPaste(spec)).error : "";
        if (wrong)
            toast.say("--spec: " + wrong, true);
        else if (spec)
            work.replace(Model.specFromPaste(spec));
        if (size)
            work.resize(+size[1], +size[2], null);
        work.spread();
        work.past = [];
        const file = Quickshell.env("HYPRSHAPES_EDITOR_FILE");
        if (file)
            open.ask(file);
        if (!open.path)
            open.path = (Quickshell.env("HYPRSHAPES_EDITOR_CWD") || Quickshell.env("HOME")) + "/";
        if (!save.path)
            save.path = Quickshell.env("HOME") + "/shape.lua";
        ready = true;
    }
    property bool ready: false

    FileView {
        id: session
        path: root.stateHome + "/hyprshapes-editor/session.json"
        blockLoading: true
        printErrors: false
    }
    // kept as it changes: the next start goes on from here, whatever ended this one
    readonly property string kept: JSON.stringify({
        spec: work.text, w: work.w, h: work.h, minW: work.minW, minH: work.minH, maxW: work.maxW, maxH: work.maxH,
        grid: work.grid, snap: work.snap, gridStep: work.gridStep, theme: Theme.choice, name: bar.name, field: bar.field,
        widget: canvas.guest.path || open.path, saved: save.path
    })
    onKeptChanged: if (ready && !side.playing && !canvas.grabbed)
        keep.restart()
    Timer {
        id: keep
        interval: 300
        onTriggered: session.setText(root.kept)
    }

    Doc {
        id: work
        scale: win.devicePixelRatio > 0 ? win.devicePixelRatio : 1
        guestRegion: canvas.guest.kind === "qml" ? canvas.guest.region : null
        onReplaced: canvas.fit()
    }

    TryIt {
        id: tryit
        doc: work
        onFailed: why => toast.say(why, true)
    }

    FloatingWindow {
        id: win
        title: "hyprshapes editor"
        implicitWidth: 1280
        implicitHeight: 820
        minimumSize: Qt.size(860, 560)
        color: Theme.stage
        onClosed: Qt.quit()

        Item {
            id: all
            anchors.fill: parent
            focus: true

            Component.onCompleted: {
                root.start();
                canvas.forceActiveFocus();
            }

            // NumField's Ctrl+Z
            function stepHistory(again) {
                if (again)
                    work.redo();
                else
                    work.undo();
            }

            // The keyboard is the canvas's unless a field or a dialog has it:
            // when what had it goes away (a field of a part no longer
            // selected, Escape), it comes back here.
            readonly property bool asking: open.visible || save.visible || presets.visible || drop.visible
            // Not while another window is in front: Qt gives it back by itself.
            readonly property Item typing: Window.activeFocusItem
            readonly property bool front: Window.active
            onTypingChanged: Qt.callLater(home)
            onFrontChanged: Qt.callLater(home)
            function home() {
                if (front && !asking && (!typing || typing === Window.contentItem))
                    canvas.forceActiveFocus();
            }

            // keys no field has taken
            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier, shift = event.modifiers & Qt.ShiftModifier;
                const far = shift ? 10 : 1;
                event.accepted = true;
                if (asking)
                    return;
                if (canvas.grabbed) {
                    // nothing else changes the shape under a drag
                    if (event.key === Qt.Key_Escape)
                        canvas.cancel();
                    return;
                }
                if (ctrl)
                    switch (event.key) {
                    case Qt.Key_Z:
                        return shift ? work.redo() : work.undo();
                    case Qt.Key_Y:
                        return work.redo();
                    case Qt.Key_C:
                        return shift ? root.copy(bar.lua, "Lua copied") : root.copy(work.text, "Spec copied");
                    case Qt.Key_V:
                        return root.paste();
                    case Qt.Key_O:
                        return open.ask(open.path);
                    case Qt.Key_S:
                        return save.ask();
                    case Qt.Key_T:
                        return tryit.toggle();
                    case Qt.Key_0:
                        return canvas.fit();
                    case Qt.Key_Plus:
                    case Qt.Key_Equal:
                        return canvas.zoomBy(1.25, canvas.width / 2, canvas.height / 2);
                    case Qt.Key_Minus:
                        return canvas.zoomBy(0.8, canvas.width / 2, canvas.height / 2);
                    case Qt.Key_E:
                        return bar.edit();
                    }
                else
                    switch (event.key) {
                    case Qt.Key_Left:
                        return work.nudge(-far, 0);
                    case Qt.Key_Right:
                        return work.nudge(far, 0);
                    case Qt.Key_Up:
                        return work.nudge(0, -far);
                    case Qt.Key_Down:
                        return work.nudge(0, far);
                    case Qt.Key_Delete:
                    case Qt.Key_Backspace:
                        return work.removeSelected();
                    case Qt.Key_Escape:
                        if (canvas.using)
                            canvas.using = false;
                        else
                            work.select(null);
                        return;
                    case Qt.Key_G:
                        work.grid = !work.grid;
                        return;
                    case Qt.Key_S:
                        work.snap = !work.snap;
                        return;
                    case Qt.Key_BracketLeft:
                    case Qt.Key_BracketRight: {
                        // the point or rectangle before, or after
                        const p = work.sel && work.spec.parts[work.sel.part];
                        const n = !p ? 0 : p.type === "poly" ? p.nums.length / 2 : p.type === "rects" ? p.nums.length / 4 : 0;
                        if (n)
                            work.select({ part: work.sel.part, item: (work.sel.item + (event.key === Qt.Key_BracketRight ? 1 : n - (work.sel.item < 0 ? 0 : 1))) % n });
                        return;
                    }
                    }
                event.accepted = false;
            }

            Rectangle {
                id: top
                width: parent.width
                height: 48
                color: Theme.panel
                z: 2

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.line
                }
                Row {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Btn {
                        objectName: "presets"
                        icon: "presets"
                        text: "Start from"
                        tip: "Plain shapes and those of the examples"
                        onClicked: presets.show()
                    }
                    Btn {
                        objectName: "open"
                        icon: "file"
                        text: "Open widget"
                        tip: "Put a Quickshell or QtQuick file, or a picture, under the outline (Ctrl+O)"
                        onClicked: open.ask(open.path)
                    }
                    Item {
                        width: 10
                        height: 1
                    }
                    Btn {
                        objectName: "undo"
                        icon: "undo"
                        flat: true
                        enabled: work.canUndo
                        tip: "Undo (Ctrl+Z)"
                        onClicked: work.undo()
                    }
                    Btn {
                        objectName: "redo"
                        icon: "redo"
                        flat: true
                        enabled: work.canRedo
                        tip: "Redo (Ctrl+Shift+Z)"
                        onClicked: work.redo()
                    }
                    Item {
                        width: 10
                        height: 1
                    }
                    Btn {
                        objectName: "snap"
                        icon: "snap"
                        on: work.snap
                        tip: "Stick to edges, points and the middle (S). Alt while dragging: neither this nor the grid"
                        onClicked: work.snap = !work.snap
                    }
                    Btn {
                        objectName: "grid"
                        icon: "grid"
                        on: work.grid
                        tip: "Move by the grid (G); numbers in % move by whole per cent"
                        onClicked: work.grid = !work.grid
                    }
                    NumField {
                        objectName: "gridStep"
                        width: 62
                        plain: true
                        enabled: work.grid
                        opacity: work.grid ? 1 : 0.5
                        value: ({ v: work.gridStep })
                        onGiven: v => work.gridStep = Math.max(1, Math.min(100, Math.round(v)))
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Btn {
                        icon: "minus"
                        flat: true
                        tip: "Zoom out (Ctrl+wheel, Ctrl+-)"
                        onClicked: canvas.zoomBy(0.8, canvas.width / 2, canvas.height / 2)
                    }
                    Label {
                        width: 44
                        height: Theme.row
                        horizontalAlignment: Text.AlignHCenter
                        text: Math.round(canvas.zoom * 100) + "%"
                        color: Theme.dim
                    }
                    Btn {
                        icon: "plus"
                        flat: true
                        tip: "Zoom in (Ctrl+wheel, Ctrl++)"
                        onClicked: canvas.zoomBy(1.25, canvas.width / 2, canvas.height / 2)
                    }
                    Btn {
                        objectName: "fit"
                        icon: "fit"
                        flat: true
                        on: canvas.fitted
                        tip: "All of the window (Ctrl+0)"
                        onClicked: canvas.fit()
                    }
                    Item {
                        width: 10
                        height: 1
                    }
                    Btn {
                        objectName: "try"
                        icon: "try"
                        text: "Try it"
                        on: tryit.on
                        tip: "A real window with this shape, by the plugin running in this Hyprland (Ctrl+T)"
                        onClicked: tryit.toggle()
                    }
                    Btn {
                        objectName: "theme"
                        icon: Theme.dark ? "sun" : "moon"
                        flat: true
                        tip: Theme.dark ? "Light" : "Dark"
                        onClicked: Theme.choice = Theme.dark ? "light" : "dark"
                    }
                }
            }

            Stage {
                id: canvas
                doc: work
                anchors.top: top.bottom
                anchors.left: parent.left
                anchors.right: side.left
                anchors.bottom: bar.top
                focus: true
                onAsked: p => open.ask(p)
                Component.onCompleted: fit()
            }
            Connections {
                target: canvas.guest
                // a widget comes in at its own size
                function onSized(w, h, minW, minH, maxW, maxH) {
                    work.resize(w, h, "widget");
                    if (minW > 0 && minH > 0) {
                        work.minW = minW;
                        work.minH = minH;
                    }
                    if (maxW > 0 && maxH > 0) {
                        work.maxW = maxW;
                        work.maxH = maxH;
                    }
                    work.spread();
                    canvas.fit();
                }
                function onShownChanged() {
                    if (!canvas.guest.shown)
                        canvas.using = false;
                }
            }

            Side {
                id: side
                doc: work
                stage: canvas
                menu: drop
                width: 292
                anchors.top: top.bottom
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                onOpening: open.ask(open.path)
            }

            SpecBar {
                id: bar
                doc: work
                height: 168
                anchors.left: parent.left
                anchors.right: side.left
                anchors.bottom: parent.bottom
                onCopied: (text, what) => root.copy(text, what)
                onSaving: save.ask()
            }

            OpenSheet {
                id: open
                onOpened: p => canvas.guest.load(p)
                onClosed: canvas.forceActiveFocus()
            }
            SaveSheet {
                id: save
                lua: bar.lua
                spec: work.text
                onSaved: p => toast.say("Saved " + p)
                onClosed: canvas.forceActiveFocus()
            }
            PresetSheet {
                id: presets
                onPicked: p => work.replace(p.spec, p.w, p.h)
                onClosed: canvas.forceActiveFocus()
            }
            Popup {
                id: drop
                onVisibleChanged: if (!visible)
                    canvas.forceActiveFocus()
            }

            Rectangle {
                id: toast
                property bool bad: false
                function say(what, wrong) {
                    words.text = what.length > 300 ? what.substring(0, 300) + "\u2026" : what;
                    bad = !!wrong;
                    opacity = 1;
                    gone.interval = wrong ? 6000 : 1800;
                    gone.restart();
                }
                z: 60
                x: canvas.x + (canvas.width - width) / 2
                y: bar.y - height - 14
                width: Math.min(canvas.width - 40, words.implicitWidth + 28)
                height: words.height + 16
                radius: 9
                color: Theme.dark ? "#e8eaef" : "#23262d"
                border.width: bad ? 2 : 0
                border.color: Theme.error
                opacity: 0
                visible: opacity > 0 && !all.asking
                Behavior on opacity {
                    NumberAnimation {
                        duration: 140
                    }
                }
                Label {
                    id: words
                    objectName: "toast"
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, canvas.width - 68)
                    wrapMode: Text.Wrap
                    color: Theme.dark ? "#1c1f26" : "#f3f4f7"
                }
                Timer {
                    id: gone
                    onTriggered: toast.opacity = 0
                }
            }
            TipLayer {
                anchors.fill: parent
                z: 70

                // A press anywhere but in the field being typed in ends the
                // typing: the number counts before what was pressed does, and
                // Delete and the arrows are the canvas's again. It only looks:
                // the press goes on to what is under it.
                PointHandler {
                    acceptedButtons: Qt.AllButtons
                    onActiveChanged: {
                        if (!active)
                            return;
                        Tips.text = "";
                        if (all.asking)
                            return;
                        // (none known while the window has no keyboard)
                        const f = all.typing;
                        if (f && (f.cursorPosition === undefined || f.contains(f.mapFromItem(null, point.scenePosition.x, point.scenePosition.y))))
                            return;
                        canvas.forceActiveFocus();
                    }
                }
            }
        }
    }

    // tests/editor/run.py looks in through this; there only when asked for
    LazyLoader {
        active: root.testing
        TestPort {
            doc: work
            stage: canvas
            specs: bar
            panel: side
            live: tryit
            top: all
        }
    }
}

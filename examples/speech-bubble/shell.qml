// hyprshapes demo: speech-bubble -- a glass speech-bubble toast / scratch note.
//
// The window is a fixed 440x220. Two shapes, switchable at runtime:
//   say   : one polygon, body + tail, rounded:   poly:... round:22/10
//           convex corners get r=22, the two concave corners where the tail
//           meets the body get a 10 px fillet, the tip the largest arc that fits.
//   think : a union, rounded body + two "thought" dots:
//           rects:0,0,440,168 | ellipse:54,176,26,20 | ellipse:30,200,16,16 round:22/10
// The Canvas below runs the same corner algorithm as the plugin
// (src/shape/ShapeGeom.cpp applyCorners), so drawing and outline agree.
//
// Environment: HSB_MESSAGE (initial text), HSB_MODE (say|think),
// HSB_TIMEOUT (seconds until it dismisses itself, 0 = stay; default 0 when
// there is no message, i.e. a scratch note, else 9).
import QtQuick
import Quickshell

ShellRoot {
    FloatingWindow {
        id: win
        title: "hyprshapes-demo:speech-bubble"

        readonly property int w: 440
        readonly property int h: 220
        readonly property int bodyH: 168
        implicitWidth: w
        implicitHeight: h
        minimumSize: Qt.size(w, h)
        maximumSize: Qt.size(w, h)
        color: "transparent"

        // ---- configuration from the environment --------------------------
        readonly property string initialMessage: String(Quickshell.env("HSB_MESSAGE") ?? "")
        property string mode: String(Quickshell.env("HSB_MODE") ?? "") === "think" ? "think" : "say"
        readonly property real timeoutSecs: {
            const t = Quickshell.env("HSB_TIMEOUT");
            if (t !== null && t !== undefined && String(t) !== "" && !isNaN(Number(t)))
                return Math.max(0, Number(t));
            return initialMessage === "" ? 0 : 9;
        }
        property bool pinned: timeoutSecs === 0

        // ---- geometry (logical px, window top left) -----------------------
        readonly property int round: 22
        readonly property int fillet: 10
        // body + tail, clockwise on screen (the plugin's orientation)
        readonly property var sayPoly: [[0, 0], [w, 0], [w, bodyH], [108, bodyH], [30, 216], [60, bodyH], [0, bodyH]]
        readonly property var thinkRect: [[0, 0], [w, 0], [w, bodyH], [0, bodyH]]
        readonly property var dots: [[54, 176, 26, 20], [30, 200, 16, 16]]

        function polyArg(p) {
            return p.map(v => v[0] + " " + v[1]).join(",");
        }
        readonly property string saySpec: "poly:" + polyArg(sayPoly) + " round:" + round + "/" + fillet
        readonly property string thinkSpec: "rects:0,0," + w + "," + bodyH
            + dots.map(d => " | ellipse:" + d.join(",")).join("") + " round:" + round + "/" + fillet
        readonly property string spec: mode === "think" ? thinkSpec : saySpec

        function applyShape() {
            Quickshell.execDetached(["hyprctl", "eval",
                'hl.plugin.hyprshapes.set("title:' + title + '", "' + spec + '")']);
        }
        onSpecChanged: { applyShape(); bubble.requestPaint(); rim.requestPaint(); }
        Component.onCompleted: applyShape()

        // Port of applyCorners() for one contour: emits the outline as canvas
        // path commands (lines and exact arcs; the plugin flattens the same
        // arcs to within 1/4 device px).
        function tracePath(ctx, pts, convex, concave) {
            const SPIKE = 170 * Math.PI / 180;
            const N = pts.length;
            let first = true;
            const to = (x, y) => { if (first) { ctx.moveTo(x, y); first = false; } else ctx.lineTo(x, y); };
            for (let i = 0; i < N; ++i) {
                const P = pts[(i + N - 1) % N], V = pts[i], Q = pts[(i + 1) % N];
                const LIN = Math.hypot(V[0] - P[0], V[1] - P[1]), LOUT = Math.hypot(Q[0] - V[0], Q[1] - V[1]);
                if (LIN < 1e-9 || LOUT < 1e-9) { to(V[0], V[1]); continue; }
                const DIN = [(V[0] - P[0]) / LIN, (V[1] - P[1]) / LIN];
                const DOUT = [(Q[0] - V[0]) / LOUT, (Q[1] - V[1]) / LOUT];
                const CR = DIN[0] * DOUT[1] - DIN[1] * DOUT[0], DT = DIN[0] * DOUT[0] + DIN[1] * DOUT[1];
                if (Math.abs(CR) < 1e-6 && DT > 0) { to(V[0], V[1]); continue; }
                const AMOUNT = CR > 0 ? convex : concave;
                const LIMIT = Math.min(LIN, LOUT) / 2;
                if (!(AMOUNT > 1e-9)) { to(V[0], V[1]); continue; }
                const ALPHA = Math.atan2(CR, DT);
                if (Math.abs(ALPHA) > SPIKE) {
                    const T = Math.min(AMOUNT * Math.tan(SPIKE / 2), LIMIT);
                    to(V[0] - DIN[0] * T, V[1] - DIN[1] * T);
                    to(V[0] + DOUT[0] * T, V[1] + DOUT[1] * T);
                    continue;
                }
                const TANH = Math.abs(CR) / (1 + DT);
                const T = Math.min(AMOUNT * TANH, LIMIT);
                const RHO = T / TANH;
                if (!(T > 1e-9) || !(RHO > 1e-9)) { to(V[0], V[1]); continue; }
                const P1 = [V[0] - DIN[0] * T, V[1] - DIN[1] * T];
                const NRM = CR > 0 ? [-DIN[1], DIN[0]] : [DIN[1], -DIN[0]];
                const C = [P1[0] + NRM[0] * RHO, P1[1] + NRM[1] * RHO];
                const A0 = Math.atan2(P1[1] - C[1], P1[0] - C[0]);
                to(P1[0], P1[1]);
                // canvas angles grow clockwise on screen, as ALPHA does
                ctx.arc(C[0], C[1], RHO, A0, A0 + ALPHA, ALPHA < 0);
            }
            ctx.closePath();
        }
        function shapePath(ctx) {
            ctx.beginPath();
            if (mode === "think") {
                tracePath(ctx, thinkRect, round, fillet);
                for (const d of dots) {
                    ctx.ellipse(d[0], d[1], d[2], d[3]);
                }
            } else {
                tracePath(ctx, sayPoly, round, fillet);
            }
        }

        // ---- palette --------------------------------------------------------
        readonly property color neonA: "#38f9ff"
        readonly property color neonB: "#c04bff"
        readonly property color accent: "#ff4fa3"
        readonly property color ink: "#e8ecff"
        readonly property color dim: "#8a90b8"

        // animation clock (drives the rim sweep and the avatar pulse)
        property real phase
        NumberAnimation on phase { from: 0; to: 1; duration: 4200; loops: Animation.Infinite }

        // ---- the bubble body ---------------------------------------------
        Canvas {
            id: bubble
            anchors.fill: parent
            antialiasing: true
            onPaint: {
                const c = getContext("2d");
                c.reset();
                win.shapePath(c);
                let g = c.createLinearGradient(0, 0, win.w * 0.4, win.h);
                g.addColorStop(0, Qt.rgba(0.10, 0.12, 0.24, 0.94));
                g.addColorStop(0.55, Qt.rgba(0.05, 0.06, 0.13, 0.95));
                g.addColorStop(1, Qt.rgba(0.08, 0.03, 0.14, 0.96));
                c.fillStyle = g;
                c.fill();
                // glass sheen on the top half, clipped to the shape
                c.save();
                c.clip();
                let s = c.createLinearGradient(0, 0, 0, win.bodyH * 0.6);
                s.addColorStop(0, Qt.rgba(1, 1, 1, 0.09));
                s.addColorStop(1, Qt.rgba(1, 1, 1, 0));
                c.fillStyle = s;
                c.fillRect(0, 0, win.w, win.bodyH * 0.6);
                // soft neon bloom in the corner opposite the tail
                let r = c.createRadialGradient(win.w - 40, 10, 0, win.w - 40, 10, 220);
                r.addColorStop(0, Qt.rgba(0.75, 0.29, 1, 0.20));
                r.addColorStop(1, Qt.rgba(0.75, 0.29, 1, 0));
                c.fillStyle = r;
                c.fillRect(0, 0, win.w, win.h);
                c.restore();
            }
        }

        // neon rim drawn just INSIDE the outline (clipped), so nothing is
        // painted outside the shape; Hyprland's border goes outside it.
        Canvas {
            id: rim
            anchors.fill: parent
            antialiasing: true
            renderStrategy: Canvas.Threaded
            property real p: win.phase
            onPChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                win.shapePath(c);
                c.save();
                c.clip();
                const a = win.phase * 2 * Math.PI;
                const cx = win.w / 2, cy = win.h / 2, R = win.w;
                let g = c.createLinearGradient(cx + Math.cos(a) * R, cy + Math.sin(a) * R,
                                               cx - Math.cos(a) * R, cy - Math.sin(a) * R);
                g.addColorStop(0, win.neonA);
                g.addColorStop(0.5, win.neonB);
                g.addColorStop(1, win.accent);
                c.strokeStyle = g;
                c.lineWidth = 3;      // 1.5 px visible inside the clip
                win.shapePath(c);
                c.stroke();
                c.restore();
            }
        }

        // ---- content (inside the body rectangle only) ---------------------
        Item {
            id: content
            x: 18; y: 14
            width: win.w - 36
            height: win.bodyH - 24
            opacity: 0
            Component.onCompleted: popIn.start()
            HoverHandler { id: hover }
            ParallelAnimation {
                id: popIn
                NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: 380; easing.type: Easing.OutCubic }
                NumberAnimation { target: content; property: "y"; from: 26; to: 14; duration: 520; easing.type: Easing.OutBack }
            }

            // header row
            Row {
                id: header
                spacing: 10
                height: 26
                // pulsing avatar orb
                Rectangle {
                    width: 22; height: 22; radius: 11
                    anchors.verticalCenter: parent.verticalCenter
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: win.neonA }
                        GradientStop { position: 1; color: win.neonB }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        readonly property real k: 0.5 + 0.5 * Math.sin(win.phase * 4 * Math.PI)
                        width: 8 + 6 * k; height: width; radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.35 + 0.4 * k)
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.mode === "think" ? "thinking…" : (win.initialMessage === "" ? "quick note" : "says")
                    color: win.ink
                    font { family: "sans-serif"; pixelSize: 14; weight: Font.DemiBold; letterSpacing: 0.4 }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDateTime(clock.date, "hh:mm")
                    color: win.dim
                    font { family: "monospace"; pixelSize: 12 }
                }
            }
            SystemClock { id: clock; precision: SystemClock.Minutes }

            // header buttons
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: header.verticalCenter
                spacing: 6
                Pill { label: win.mode === "say" ? "think" : "say"; onClicked: win.mode = win.mode === "say" ? "think" : "say" }
                Pill { label: win.pinned ? "pinned" : "pin"; active: win.pinned; onClicked: win.pinned = !win.pinned }
                Pill { label: "copy"; onClicked: Quickshell.execDetached(["wl-copy", "--", editor.text]) }
                Pill { label: "×"; onClicked: Qt.quit() }
            }

            // the message / note
            Flickable {
                id: flick
                anchors { top: header.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 10 }
                contentHeight: editor.contentHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                function ensureVisible(r) {
                    if (contentY >= r.y) contentY = r.y;
                    else if (contentY + height <= r.y + r.height) contentY = r.y + r.height - height;
                }
                TextEdit {
                    id: editor
                    width: flick.width
                    wrapMode: TextEdit.Wrap
                    color: win.ink
                    selectionColor: Qt.rgba(0.75, 0.29, 1, 0.55)
                    selectedTextColor: "white"
                    font { family: "sans-serif"; pixelSize: 17; weight: Font.Medium }
                    focus: true
                    onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)
                    onTextChanged: if (activeFocus && typer.done) win.pinned = true
                    Keys.onEscapePressed: Qt.quit()
                    Keys.onPressed: e => {
                        if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) {
                            Quickshell.execDetached(["wl-copy", "--", editor.text]);
                            Qt.quit();
                            e.accepted = true;
                        }
                    }
                    Text {
                        visible: editor.text === ""
                        text: "Type a note…   Ctrl+Enter copies & closes, Esc closes"
                        color: win.dim
                        font: editor.font
                    }
                }
            }

            // typewriter reveal of the initial message
            Timer {
                id: typer
                property int n: 0
                property bool done: win.initialMessage === ""
                interval: 18
                repeat: true
                running: !done
                onTriggered: {
                    n = Math.min(win.initialMessage.length, n + 1);
                    editor.text = win.initialMessage.slice(0, n);
                    editor.cursorPosition = n;
                    if (n >= win.initialMessage.length) done = true;
                }
            }

            // auto-dismiss countdown, a thin neon line; pauses on hover / pin
            Rectangle {
                id: track
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 4; rightMargin: 4 }
                height: 2; radius: 1
                color: Qt.rgba(1, 1, 1, 0.06)
                visible: win.timeoutSecs > 0
                Rectangle {
                    height: parent.height; radius: 1
                    width: parent.width * win.remaining
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: win.neonA }
                        GradientStop { position: 1; color: win.accent }
                    }
                }
            }
        }

        // countdown state
        property real remaining: 1
        Timer {
            interval: 50
            repeat: true
            running: win.timeoutSecs > 0 && !win.pinned && !hover.hovered && typer.done
            onTriggered: {
                win.remaining = Math.max(0, win.remaining - interval / 1000 / win.timeoutSecs);
                if (win.remaining <= 0) Qt.quit();
            }
        }
    }

    component Pill: Rectangle {
        id: pill
        property string label
        property bool active: false
        signal clicked
        width: Math.max(26, t.implicitWidth + 16)
        height: 22
        radius: 11
        color: active ? Qt.rgba(0.75, 0.29, 1, 0.35) : (ma.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06))
        border.width: 1
        border.color: active || ma.containsMouse ? Qt.rgba(0.22, 0.98, 1, 0.6) : Qt.rgba(1, 1, 1, 0.12)
        Behavior on color { ColorAnimation { duration: 140 } }
        Text {
            id: t
            anchors.centerIn: parent
            text: pill.label
            color: "#e8ecff"
            font { family: "sans-serif"; pixelSize: 12; weight: Font.Medium }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.clicked() }
    }
}

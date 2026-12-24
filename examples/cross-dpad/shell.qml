pragma ComponentBehavior: Bound
// hyprshapes demo: a cross-shaped d-pad.
// Hyprland spec (window 320x320):  cross:30%,30% cut:18/8
//   30% of 320 = 96 px arms, centred: they span 112..208 on each axis.
//   cut:18/8 = convex corners chamfered 18 px, concave (inner) corners 8 px.
// The outline below is that exact polygon, so the drawn pad and the
// plugin's border / shadow / hit area agree to the pixel. Everything outside
// it is transparent, and with hyprshapes input=1 the four empty corners
// pass the pointer through to the windows behind.
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

ShellRoot {
    FloatingWindow {
        id: win
        title: "hyprshapes-demo:cross-dpad"
        color: "transparent"
        implicitWidth: 320
        implicitHeight: 320
        minimumSize: Qt.size(320, 320)
        maximumSize: Qt.size(320, 320)

        // geometry, mirrors the spec
        readonly property int side: 320
        readonly property int arm: 96                 // 30%
        readonly property int a: (side - arm) / 2     // 112
        readonly property int b: a + arm              // 208
        readonly property int c: 18                   // convex cut
        readonly property int m: 8                    // concave cut

        // palette
        readonly property color neonA: "#38f9d7"
        readonly property color neonB: "#a855f7"
        readonly property color ink: "#e6f1ff"
        readonly property color dim: "#7f8aa8"

        // live state
        property int volume: -1
        property bool muted: false
        property int brightness: -1
        property real phase: 0
        property string flash: ""

        NumberAnimation on phase {
            from: 0; to: 1; duration: 6000
            loops: Animation.Infinite; running: true
        }

        // ---- system helpers -------------------------------------------
        function run(cmd) { Quickshell.execDetached(cmd); refreshSoon.restart(); }
        function volumeStep(up) {
            run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", up ? "5%+" : "5%-"]);
            showFlash(up ? "VOL +" : "VOL -");
        }
        function toggleMute() {
            run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
            showFlash("MUTE");
        }
        function brightnessStep(up) {
            run(["brightnessctl", "-q", "set", up ? "5%+" : "5%-"]);
            showFlash(up ? "LUX +" : "LUX -");
        }
        function workspaceStep(next) {
            const rel = next ? "e+1" : "e-1";
            if (Hyprland.usingLua)
                Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + rel + "\" })");
            else
                Hyprland.dispatch("workspace " + rel);
            showFlash(next ? "WS ›" : "‹ WS");
        }
        function showFlash(t) { flash = t; flashTimer.restart(); }

        Timer { id: flashTimer; interval: 900; onTriggered: win.flash = "" }
        Timer { id: refreshSoon; interval: 120; onTriggered: win.refresh() }
        Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: win.refresh() }
        function refresh() { volProc.running = true; briProc.running = true; }

        Process {
            id: volProc
            command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
            stdout: StdioCollector {
                onStreamFinished: {
                    const mt = text.match(/Volume:\s*([0-9.]+)/);
                    if (mt) win.volume = Math.round(parseFloat(mt[1]) * 100);
                    win.muted = text.indexOf("MUTED") >= 0;
                }
            }
        }
        Process {
            id: briProc
            command: ["brightnessctl", "-m"]
            stdout: StdioCollector {
                onStreamFinished: {
                    const f = text.trim().split(",");
                    if (f.length >= 4) win.brightness = parseInt(f[3]);
                }
            }
        }
        SystemClock { id: clock; precision: SystemClock.Minutes }

        // ---- the pad ----------------------------------------------------
        Item {
            id: pad
            anchors.fill: parent

            // body: the exact spec outline
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0; x2: win.side; y2: win.side
                        GradientStop { position: 0.0; color: "#e6141a2e" }
                        GradientStop { position: 0.5; color: "#f00b0f1c" }
                        GradientStop { position: 1.0; color: "#e61a1030" }
                    }
                    PathPolyline { path: outline.points }
                }
            }

            // glass sheen on the upper half
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0; x2: 0; y2: win.side * 0.55
                        GradientStop { position: 0.0; color: "#26ffffff" }
                        GradientStop { position: 1.0; color: "#00ffffff" }
                    }
                    PathPolyline { path: outline.points }
                }
            }

            // inner neon rim, 1.5 px inside the outline, colour drifting
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeWidth: 1.5
                    joinStyle: ShapePath.MiterJoin
                    strokeColor: Qt.hsla(0.47 + 0.25 * (0.5 - 0.5 * Math.cos(win.phase * 2 * Math.PI)), 0.9, 0.62, 0.55)
                    PathPolyline { path: outline.inset(2) }
                }
            }

            QtObject {
                id: outline
                // clockwise, starting on the top arm; matches cross:30%,30% cut:18/8
                function poly(d) {
                    const a = win.a + d, b = win.b - d, W = win.side - d, o = d;
                    // chamfers shrink slightly with the inset so edges stay parallel
                    const c = win.c - d * 0.414, m = win.m + d * 0.414;
                    const p = [
                        [a + c, o], [b - c, o], [b, o + c], [b, win.a - m + d], [b + m, win.a + d],
                        [W - c, win.a + d], [W, win.a + d + c], [W, win.b - d - c], [W - c, win.b - d],
                        [b + m, win.b - d], [b, win.b - d + m], [b, W - c], [b - c, W],
                        [a + c, W], [a, W - c], [a, win.b - d + m], [a - m, win.b - d],
                        [o + c, win.b - d], [o, win.b - d - c], [o, win.a + d + c], [o + c, win.a + d],
                        [a - m, win.a + d], [a, win.a - m + d], [a, o + c], [a + c, o]
                    ];
                    return p.map(q => Qt.point(q[0], q[1]));
                }
                readonly property var points: poly(0)
                function inset(d) { return poly(d); }
            }

            // ---- arms -------------------------------------------------------
            component Arm: MouseArea {
                id: armArea
                property string glyph
                property string label
                property real dx: 0
                property real dy: 0
                signal fire()
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { fire(); pulse.restart(); }
                onPressAndHold: repeatTimer.start()
                onReleased: repeatTimer.stop()
                Timer { id: repeatTimer; interval: 110; repeat: true; onTriggered: armArea.fire() }

                Rectangle {   // hover glow, stays inside the arm
                    anchors.fill: parent
                    anchors.margins: 14
                    radius: 10
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(0.22, 0.98, 0.84, armArea.containsMouse ? 0.16 : 0.0) }
                        GradientStop { position: 1; color: Qt.rgba(0.66, 0.33, 0.97, armArea.containsMouse ? 0.16 : 0.0) }
                    }
                }
                Column {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: armArea.dx * (armArea.pressed ? 3 : 0)
                    anchors.verticalCenterOffset: armArea.dy * (armArea.pressed ? 3 : 0)
                    spacing: 2
                    Behavior on anchors.horizontalCenterOffset { NumberAnimation { duration: 90 } }
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 90 } }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: armArea.glyph
                        font.family: "sans-serif"; font.pixelSize: 26
                        color: armArea.containsMouse ? win.neonA : win.ink
                        scale: pulse.running ? 1.25 : 1.0
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: 160 } }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: armArea.label
                        font.family: "monospace"; font.pixelSize: 10; font.letterSpacing: 2
                        color: win.dim
                    }
                }
                Timer { id: pulse; interval: 160 }
            }

            Arm {   // top
                x: win.a; y: 0; width: win.arm; height: win.a
                glyph: "▲"; label: "VOL"; dy: -1
                onFire: win.volumeStep(true)
            }
            Arm {   // bottom
                x: win.a; y: win.b; width: win.arm; height: win.side - win.b
                glyph: "▼"; label: "VOL"; dy: 1
                onFire: win.volumeStep(false)
            }
            Arm {   // left
                x: 0; y: win.a; width: win.a; height: win.arm
                glyph: "◀"; label: "WS"; dx: -1
                onFire: win.workspaceStep(false)
            }
            Arm {   // right
                x: win.b; y: win.a; width: win.side - win.b; height: win.arm
                glyph: "▶"; label: "WS"; dx: 1
                onFire: win.workspaceStep(true)
            }

            // ---- centre hub -------------------------------------------------
            MouseArea {
                id: hub
                x: win.a; y: win.a; width: win.arm; height: win.arm
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: win.toggleMute()

                // volume ring + brightness ring
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {   // track
                        fillColor: "transparent"; strokeColor: "#1fffffff"; strokeWidth: 4
                        capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 48; centerY: 48; radiusX: 38; radiusY: 38; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {   // volume
                        fillColor: "transparent"; strokeWidth: 4
                        strokeColor: win.muted ? "#ff4d6d" : win.neonA
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: 48; centerY: 48; radiusX: 38; radiusY: 38; startAngle: -90
                            sweepAngle: 360 * Math.max(0, Math.min(1, win.volume / 100))
                            Behavior on sweepAngle { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }
                    }
                    ShapePath {   // brightness, inner
                        fillColor: "transparent"; strokeWidth: 2
                        strokeColor: win.neonB
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: 48; centerY: 48; radiusX: 31; radiusY: 31; startAngle: -90
                            sweepAngle: 360 * Math.max(0, Math.min(1, win.brightness / 100))
                            Behavior on sweepAngle { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }
                    }
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: win.flash !== "" ? win.flash
                              : win.muted ? "MUTE"
                              : win.volume >= 0 ? win.volume + "%" : "--"
                        font.family: "sans-serif"; font.pixelSize: 17; font.weight: Font.DemiBold
                        color: win.muted ? "#ff4d6d" : win.ink
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "WS " + (Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.name : "?")
                        font.family: "monospace"; font.pixelSize: 9; font.letterSpacing: 1
                        color: win.neonA
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatTime(clock.date, "hh:mm")
                        font.family: "monospace"; font.pixelSize: 9
                        color: win.dim
                    }
                }
            }

            // wheel anywhere on the pad: brightness
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (ev) => { if (ev.angleDelta.y !== 0) win.brightnessStep(ev.angleDelta.y > 0); }
            }
        }
    }
}

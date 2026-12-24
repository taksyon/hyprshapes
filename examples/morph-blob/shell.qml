// morph-blob: draws the polygon that morph.py hands to hyprshapes.
// The window is 480x480 and transparent; only the blob is painted, using
// the exact points morph.py wrote, so the plugin's border/shadow sit on the
// painted edge.  Run morph.py alongside (see run.sh).
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: win
        title: "hyprshapes-demo:morph-blob"
        implicitWidth: 480          // == SIZE in morph.py
        implicitHeight: 480
        minimumSize: Qt.size(480, 480)
        maximumSize: Qt.size(480, 480)
        color: "transparent"

        property var pts: []        // [[x, y], ...] in window px
        property real level: 0      // 0..1 load
        property real t: 0

        // inner points, pulled towards the centre: used for the inner glow
        // ring so every stroke stays inside the outline
        function scaled(k) {
            const c = 240;
            return pts.map(p => Qt.point(c + (p[0] - c) * k, c + (p[1] - c) * k));
        }
        function closed(list) { return list.length ? list.concat([list[0]]) : []; }

        FileView {
            id: src
            path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hyprshapes-morph-blob.json"
            printErrors: false
            onLoaded: {
                try {
                    const d = JSON.parse(src.text());
                    win.pts = d.points;
                    win.level = d.level;
                    win.t = d.t;
                } catch (e) { /* mid-start; next tick */ }
            }
        }
        // poll at the writer's rate: os.replace() swaps the inode, which file
        // watchers handle unevenly, a reload of a ~1 kB file is cheap
        Timer { interval: 40; running: true; repeat: true; onTriggered: src.reload() }

        readonly property color hot: Qt.hsla(0.83 - 0.2 * level, 1.0, 0.6, 1)
        readonly property color cold: Qt.hsla(0.52 + 0.04 * Math.sin(t * 0.3), 1.0, 0.55, 1)

        Shape {
            anchors.fill: parent
            visible: win.pts.length >= 3
            preferredRendererType: Shape.CurveRenderer   // analytic AA edges

            // body: radial glass gradient, the exact spec polygon
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 240 + 60 * Math.cos(win.t * 0.4); centerY: 200 + 40 * Math.sin(win.t * 0.5)
                    centerRadius: 260
                    focalX: centerX; focalY: centerY
                    GradientStop { position: 0.0; color: Qt.lighter(win.hot, 1.25) }
                    GradientStop { position: 0.45; color: Qt.rgba(0.20, 0.05, 0.35, 0.94) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.03, 0.02, 0.10, 0.96) }
                }
                PathPolyline { path: win.closed(win.pts.map(p => Qt.point(p[0], p[1]))) }
            }
            // inner neon rim (inset 4%), stays well inside the outline
            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.rgba(win.cold.r, win.cold.g, win.cold.b, 0.85)
                strokeWidth: 2
                joinStyle: ShapePath.RoundJoin
                PathPolyline { path: win.closed(win.scaled(0.96)) }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.rgba(win.hot.r, win.hot.g, win.hot.b, 0.35)
                strokeWidth: 1
                PathPolyline { path: win.closed(win.scaled(0.88)) }
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: 4
            visible: win.pts.length >= 3
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(clock.date, "hh:mm")
                color: "#f0f6ff"
                font { family: "sans-serif"; pixelSize: 54; weight: Font.Light; letterSpacing: 2 }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "load " + Math.round(win.level * 100) + "%  ·  " + win.pts.length + " pts"
                color: win.cold
                font { family: "monospace"; pixelSize: 13; letterSpacing: 1 }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: win.pts.length < 3
            text: "waiting for morph.py…"
            color: "#80ffffff"
            font { family: "sans-serif"; pixelSize: 14 }
        }

        SystemClock { id: clock; precision: SystemClock.Minutes }
    }
}

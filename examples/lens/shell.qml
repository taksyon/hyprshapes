// hyprshapes demo: lens -- a draggable circular magnifier / colour picker.
// Hyprland spec: "ellipse" (inscribed ellipse of the 320x320 window = a
// circle of radius 160). Everything outside that circle is transparent, and
// with hyprshapes input=1 the pointer passes through it.
//
// The zoomed image comes from Quickshell.Wayland's ScreencopyView capturing
// the lens's own monitor. To keep the lens out of its own picture, it goes
// fully transparent for a few frames while one frame is captured ("snap").
// Right click toggles a live feed instead (which shows the lens inside
// itself: an infinite-tunnel effect).
//
//   left drag : move the lens (snaps when it comes to rest)
//   wheel     : zoom 2x .. 24x
//   left click: snap again        right click: live / still
//   middle    : copy the hex colour to the clipboard (wl-copy)
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    FloatingWindow {
        id: win
        title: "hyprshapes-demo:lens"
        readonly property int size: 320
        readonly property real r: size / 2
        implicitWidth: size
        implicitHeight: size
        minimumSize: Qt.size(size, size)
        maximumSize: Qt.size(size, size)
        color: "transparent"

        readonly property color neonA: "#38f9ff"
        readonly property color neonB: "#c04bff"
        readonly property color accent: "#ff4fa3"

        // ---- state ---------------------------------------------------------
        property real zoom: 8
        property bool liveFeed: false
        property bool hiding: false          // transparent while snapping
        property point at: Qt.point(-1, -1)  // window top left, global logical px
        property point lastSnapAt: Qt.point(-2, -2)
        property string hex: "#------"
        property color picked: "#000000"

        // lens centre, in the monitor's logical coordinates
        readonly property real cx: at.x - (screen ? screen.x : 0) + r
        readonly property real cy: at.y - (screen ? screen.y : 0) + r
        // the screen area shown in the lens (a square of side 2r/zoom)
        readonly property real half: r / zoom

        function snap() {
            if (liveFeed || hiding) return;
            hiding = true;
            snapStep.step = 0;
            snapStep.start();
        }

        // hide -> wait for the transparent frame to reach the screen -> capture -> show
        Timer {
            id: snapStep
            property int step: 0
            interval: 70
            repeat: true
            onTriggered: {
                if (step === 0) {
                    scv.captureFrame();
                } else {
                    stop();
                    win.hiding = false;
                    win.lastSnapAt = win.at;
                    sampler.sample();
                }
                step++;
            }
        }

        // ---- where are we? (Hyprland knows; Wayland clients don't) ----------
        Process {
            id: where
            command: ["hyprctl", "-j", "clients"]
            stdout: StdioCollector {
                onStreamFinished: {
                    let list;
                    try { list = JSON.parse(text); } catch (e) { return; }
                    for (const c of list) {
                        if (c.title === win.title) {
                            const p = Qt.point(c.at[0], c.at[1]);
                            const moved = p.x !== win.at.x || p.y !== win.at.y;
                            win.at = p;
                            // snap once the lens has rested at a new spot
                            if (!moved && (p.x !== win.lastSnapAt.x || p.y !== win.lastSnapAt.y))
                                win.snap();
                            return;
                        }
                    }
                }
            }
        }
        Timer {
            interval: 200; running: true; repeat: true; triggeredOnStart: true
            onTriggered: if (!where.running) where.running = true
        }
        Timer {   // live feed: keep the colour readout current
            interval: 250; running: win.liveFeed; repeat: true
            onTriggered: sampler.sample()
        }

        Process { id: copier }

        // ---- capture --------------------------------------------------------
        // Full monitor, in logical size; never shown directly.
        ScreencopyView {
            id: scv
            captureSource: win.screen
            live: win.liveFeed
            paintCursor: false
            smooth: false
            width: win.screen ? win.screen.width : 1
            height: win.screen ? win.screen.height : 1
            // stays visible: zoomSrc's hideSource keeps it off screen, and an
            // invisible item would not be rendered (no frames captured)
        }

        // the zoomed square, rendered at native resolution and scaled up with
        // nearest-neighbour sampling -> crisp pixels
        ShaderEffectSource {
            id: zoomSrc
            sourceItem: scv
            hideSource: true
            live: true
            smooth: false
            sourceRect: Qt.rect(win.cx - win.half, win.cy - win.half, 2 * win.half, 2 * win.half)
            textureSize: Qt.size(Math.max(1, Math.round(2 * win.half * win.devicePixelRatio)),
                                 Math.max(1, Math.round(2 * win.half * win.devicePixelRatio)))
            width: win.size; height: win.size
            visible: false
        }

        // one physical pixel under the crosshair, for the colour readout
        ShaderEffectSource {
            id: pixSrc
            sourceItem: scv
            live: true
            smooth: false
            readonly property real px: 1 / win.devicePixelRatio
            sourceRect: Qt.rect(win.cx - px / 2, win.cy - px / 2, px, px)
            textureSize: Qt.size(1, 1)
            width: 1; height: 1
            opacity: 0
        }
        Item {
            id: sampler
            function sample() {
                if (!scv.hasContent) return;
                pixSrc.grabToImage(res => { probe.source = res.url; }, Qt.size(1, 1));
            }
            Image {
                id: probe
                width: 1; height: 1; visible: false; cache: false
                onStatusChanged: if (status === Image.Ready) reader.requestPaint()
            }
            Canvas {
                id: reader
                width: 1; height: 1; opacity: 0
                onPaint: {
                    const c = getContext("2d");
                    c.clearRect(0, 0, 1, 1);
                    c.drawImage(probe, 0, 0, 1, 1);
                    const d = c.getImageData(0, 0, 1, 1).data;
                    const h = v => ("0" + v.toString(16)).slice(-2);
                    win.hex = "#" + h(d[0]) + h(d[1]) + h(d[2]);
                    win.picked = Qt.rgba(d[0] / 255, d[1] / 255, d[2] / 255, 1);
                }
            }
        }

        // ---- the lens -------------------------------------------------------
        Item {
            id: lens
            anchors.fill: parent
            opacity: win.hiding ? 0 : 1    // no animation: must vanish at once

            // glass backdrop (seen before the first capture)
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0; color: "#1d2340" }
                    GradientStop { position: 1; color: "#05060e" }
                }
            }

            // circular mask for the zoomed image; radius r-6 so the bezel
            // covers its edge
            Rectangle {
                id: maskShape
                anchors.fill: parent
                anchors.margins: 6
                radius: width / 2
                layer.enabled: true
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                anchors.margins: 6
                source: zoomSrc
                maskEnabled: true
                maskSource: maskShape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
                visible: scv.hasContent
            }

            // pixel grid, faint, only when pixels are big enough to see it
            Canvas {
                id: grid
                anchors.fill: parent
                opacity: win.zoom >= 10 ? 0.22 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                property real cell: win.zoom / win.devicePixelRatio
                onCellChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.save();
                    c.beginPath(); c.arc(win.r, win.r, win.r - 8, 0, 2 * Math.PI); c.clip();
                    c.strokeStyle = "#000000"; c.lineWidth = 1;
                    c.beginPath();
                    // grid lines aligned to the centre pixel's edges
                    const o = win.r - cell / 2;
                    for (let k = -Math.ceil(win.r / cell); k <= Math.ceil(win.r / cell); k++) {
                        const p = o + k * cell;
                        c.moveTo(p, 0); c.lineTo(p, win.size);
                        c.moveTo(0, p); c.lineTo(win.size, p);
                    }
                    c.stroke();
                    c.restore();
                }
            }

            // bezel, ticks, crosshair: one canvas, repainted only on change
            Canvas {
                id: bezel
                anchors.fill: parent
                antialiasing: true
                property real cell: win.zoom / win.devicePixelRatio
                property color picked: win.picked
                onCellChanged: requestPaint()
                onPickedChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    const R = win.r, cx = R, cy = R;
                    c.reset();
                    // vignette: inner shadow to give the glass depth
                    let v = c.createRadialGradient(cx, cy, R * 0.55, cx, cy, R);
                    v.addColorStop(0, "rgba(0,0,0,0)");
                    v.addColorStop(1, "rgba(3,4,12,0.55)");
                    c.fillStyle = v;
                    c.beginPath(); c.arc(cx, cy, R, 0, 2 * Math.PI); c.fill();
                    // bezel ring: exactly out to the outline (radius R)
                    let lg = c.createLinearGradient(0, 0, 2 * R, 2 * R);
                    lg.addColorStop(0, win.neonA); lg.addColorStop(0.5, win.neonB); lg.addColorStop(1, win.accent);
                    c.lineWidth = 10;
                    c.strokeStyle = "#0a0c18";
                    c.beginPath(); c.arc(cx, cy, R - 5, 0, 2 * Math.PI); c.stroke();
                    c.lineWidth = 2.5;
                    c.strokeStyle = lg;
                    c.beginPath(); c.arc(cx, cy, R - 9, 0, 2 * Math.PI); c.stroke();
                    c.lineWidth = 1;
                    c.strokeStyle = "rgba(255,255,255,0.18)";
                    c.beginPath(); c.arc(cx, cy, R - 1.5, 0, 2 * Math.PI); c.stroke();
                    // ticks on the ring
                    for (let i = 0; i < 72; i++) {
                        const a = i / 72 * 2 * Math.PI, long = i % 6 === 0;
                        const r1 = R - 12, r2 = R - (long ? 22 : 16);
                        c.strokeStyle = long ? "rgba(255,255,255,0.75)" : "rgba(255,255,255,0.28)";
                        c.lineWidth = long ? 1.6 : 1;
                        c.beginPath();
                        c.moveTo(cx + r1 * Math.cos(a), cy + r1 * Math.sin(a));
                        c.lineTo(cx + r2 * Math.cos(a), cy + r2 * Math.sin(a));
                        c.stroke();
                    }
                    // crosshair: gap around the centre pixel, which gets a box
                    const g = Math.max(cell / 2 + 4, 8);
                    c.lineCap = "round";
                    for (const [col, w] of [["rgba(0,0,0,0.6)", 3.5], [win.neonA, 1.4]]) {
                        c.strokeStyle = col; c.lineWidth = w;
                        c.beginPath();
                        c.moveTo(cx - R + 30, cy); c.lineTo(cx - g, cy);
                        c.moveTo(cx + g, cy); c.lineTo(cx + R - 30, cy);
                        c.moveTo(cx, cy - R + 30); c.lineTo(cx, cy - g);
                        c.moveTo(cx, cy + g); c.lineTo(cx, cy + 46);   // stops above the readout
                        c.stroke();
                    }
                    const b = Math.max(cell, 4);
                    c.lineWidth = 3; c.strokeStyle = "rgba(0,0,0,0.6)";
                    c.strokeRect(cx - b / 2 - 1, cy - b / 2 - 1, b + 2, b + 2);
                    c.lineWidth = 1.4; c.strokeStyle = "#ffffff";
                    c.strokeRect(cx - b / 2 - 1, cy - b / 2 - 1, b + 2, b + 2);
                }
            }

            // top arc label: zoom
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 30
                text: (win.liveFeed ? "LIVE  " : "") + win.zoom.toFixed(0) + "×"
                color: win.liveFeed ? win.accent : "#e8ecff"
                font.family: "monospace"; font.pixelSize: 13; font.bold: true
                font.letterSpacing: 2
                style: Text.Outline; styleColor: "#a0000000"
            }

            // colour readout pill
            Rectangle {
                id: pill
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.r + 58
                width: 150; height: 40; radius: 20
                color: "#c00a0c18"
                border.width: 1.2
                border.color: Qt.rgba(win.neonA.r, win.neonA.g, win.neonA.b, 0.6)
                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        width: 22; height: 22; radius: 11
                        anchors.verticalCenter: parent.verticalCenter
                        color: win.picked
                        border.width: 1.5; border.color: "#ffffff"
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                    Text {
                        id: hexText
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.hex.toUpperCase()
                        color: "#f2f4ff"
                        font.family: "monospace"; font.pixelSize: 17; font.bold: true
                    }
                }
            }
            Text {
                id: toast
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: pill.bottom; anchors.topMargin: 4
                text: "copied"
                color: win.neonA
                font.family: "sans-serif"; font.pixelSize: 11; font.letterSpacing: 1.5
                opacity: 0
                NumberAnimation on opacity { id: toastFade; from: 1; to: 0; duration: 1200; running: false; easing.type: Easing.InQuad }
            }

            // snap pulse: a ring that sweeps outward after each capture
            Rectangle {
                id: pulse
                anchors.centerIn: parent
                width: 0; height: width; radius: width / 2
                color: "transparent"
                border.width: 2; border.color: win.neonA
                opacity: 0
                ParallelAnimation {
                    id: pulseAnim
                    NumberAnimation { target: pulse; property: "width"; from: 20; to: win.size - 24; duration: 520; easing.type: Easing.OutCubic }
                    NumberAnimation { target: pulse; property: "opacity"; from: 0.9; to: 0; duration: 520; easing.type: Easing.InQuad }
                }
            }
            Connections {
                target: win
                function onHidingChanged() { if (!win.hiding) pulseAnim.restart(); }
            }
        }

        // ---- input ----------------------------------------------------------
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            property point pressAt
            property bool dragged: false
            onPressed: m => { pressAt = Qt.point(m.x, m.y); dragged = false; }
            onPositionChanged: m => {
                if (!dragged && (m.buttons & Qt.LeftButton)
                    && Math.hypot(m.x - pressAt.x, m.y - pressAt.y) > 4) {
                    dragged = true;
                    win.startSystemMove();
                }
            }
            onClicked: m => {
                if (dragged) return;
                if (m.button === Qt.RightButton) {
                    win.liveFeed = !win.liveFeed;
                    if (!win.liveFeed) win.snap();
                } else if (m.button === Qt.MiddleButton) {
                    copier.command = ["wl-copy", win.hex];
                    copier.running = true;
                    toastFade.restart();
                } else {
                    win.snap();
                }
            }
            onWheel: w => {
                const z = Math.max(2, Math.min(24, win.zoom * (w.angleDelta.y > 0 ? 1.25 : 0.8)));
                win.zoom = Math.round(z);
                if (win.liveFeed) sampler.sample();
            }
        }
    }
}

// hyprshapes demo: orb-clock -- a circular analog clock / world-time orb.
// Hyprland spec: "ellipse" (inscribed ellipse of the 360x360 window = a circle
// of radius 180). Everything outside that circle is transparent, and with
// hyprshapes input=1 the pointer passes through it.
import QtQuick
import Quickshell

ShellRoot {
    FloatingWindow {
        id: win
        title: "hyprshapes-demo:orb-clock"
        readonly property int size: 360
        implicitWidth: size
        implicitHeight: size
        minimumSize: Qt.size(size, size)
        maximumSize: Qt.size(size, size)
        color: "transparent"

        // smooth time: updated every frame
        property real now: Date.now()
        FrameAnimation { running: true; onTriggered: win.now = Date.now() }
        readonly property date d: new Date(now)
        readonly property real secs: d.getSeconds() + d.getMilliseconds() / 1000
        readonly property real mins: d.getMinutes() + secs / 60
        readonly property real hours: d.getHours() % 12 + mins / 60
        readonly property real dayFrac: (d.getHours() * 3600 + d.getMinutes() * 60 + secs) / 86400

        readonly property color neonA: "#38f9ff"
        readonly property color neonB: "#c04bff"
        readonly property color accent: "#ff4fa3"

        Item {
            id: orb
            anchors.fill: parent
            readonly property real r: win.size / 2
            readonly property real cx: r
            readonly property real cy: r

            // glass body + rings + ticks + day arc (static-ish, repainted per second / minute)
            Canvas {
                id: face
                anchors.fill: parent
                antialiasing: true
                property int tick: Math.floor(win.dayFrac * 1440) // repaint each minute
                onTickChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    const R = orb.r, cx = orb.cx, cy = orb.cy;
                    c.reset();
                    // body: exactly the inscribed circle
                    let g = c.createRadialGradient(cx, cy * 0.7, 10, cx, cy, R);
                    g.addColorStop(0, "#1d2340");
                    g.addColorStop(0.75, "#0b0d1c");
                    g.addColorStop(1, "#05060e");
                    c.fillStyle = g;
                    c.beginPath(); c.arc(cx, cy, R, 0, 2 * Math.PI); c.fill();
                    // inner glow ring
                    let lg = c.createLinearGradient(0, 0, 2 * R, 2 * R);
                    lg.addColorStop(0, win.neonA); lg.addColorStop(1, win.neonB);
                    for (let i = 0; i < 6; i++) {
                        c.strokeStyle = lg;
                        c.globalAlpha = 0.05 + i * 0.03;
                        c.lineWidth = 14 - i * 2;
                        c.beginPath(); c.arc(cx, cy, R - 10, 0, 2 * Math.PI); c.stroke();
                    }
                    c.globalAlpha = 1;
                    c.lineWidth = 1.5;
                    c.beginPath(); c.arc(cx, cy, R - 10, 0, 2 * Math.PI); c.stroke();
                    // day progress arc (from midnight at the top)
                    const a0 = -Math.PI / 2, a1 = a0 + 2 * Math.PI * win.dayFrac;
                    c.strokeStyle = win.accent; c.lineCap = "round";
                    c.globalAlpha = 0.25; c.lineWidth = 9;
                    c.beginPath(); c.arc(cx, cy, R - 24, a0, a1); c.stroke();
                    c.globalAlpha = 1; c.lineWidth = 3;
                    c.beginPath(); c.arc(cx, cy, R - 24, a0, a1); c.stroke();
                    c.globalAlpha = 0.12; c.strokeStyle = "#ffffff"; c.lineWidth = 3;
                    c.beginPath(); c.arc(cx, cy, R - 24, a1, a0 + 2 * Math.PI); c.stroke();
                    c.globalAlpha = 1;
                    // ticks
                    for (let k = 0; k < 60; k++) {
                        const ang = k / 60 * 2 * Math.PI, major = k % 5 === 0;
                        const r0 = R - (major ? 50 : 42), r1 = R - 36;
                        c.strokeStyle = major ? win.neonA : "rgba(200,220,255,0.35)";
                        c.lineWidth = major ? 3 : 1.2;
                        c.beginPath();
                        c.moveTo(cx + Math.sin(ang) * r0, cy - Math.cos(ang) * r0);
                        c.lineTo(cx + Math.sin(ang) * r1, cy - Math.cos(ang) * r1);
                        c.stroke();
                    }
                }
            }

            // date + digital readout
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: orb.cy + 34
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(win.d, "hh:mm")
                    color: "#e8f4ff"; font.family: "monospace"; font.pixelSize: 26; font.weight: Font.DemiBold
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(win.d, "ddd d MMM").toUpperCase()
                    color: win.neonA; opacity: 0.8
                    font.family: "sans-serif"; font.pixelSize: 12; font.letterSpacing: 3
                }
            }
            // world time sub-dials
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: orb.cy - 78
                spacing: 26
                Repeater {
                    model: [{ n: "UTC", o: 0 }, { n: "TYO", o: 9 }, { n: "NYC", o: -5 }]
                    Column {
                        required property var modelData
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.n; color: "#8a93c0"
                            font.family: "sans-serif"; font.pixelSize: 9; font.letterSpacing: 2
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            // fixed offsets (no DST): a demo, not a tz database
                            text: {
                                const u = new Date(win.now + modelData.o * 3600000);
                                return ("0" + u.getUTCHours()).slice(-2) + ":" + ("0" + u.getUTCMinutes()).slice(-2);
                            }
                            color: "#cfd8ff"; font.family: "monospace"; font.pixelSize: 13
                        }
                    }
                }
            }

            Rectangle { // hour
                width: 7; height: 82; radius: 3.5; antialiasing: true
                x: orb.cx - width / 2; y: orb.cy - 70
                color: "#e8f4ff"
                transform: Rotation { origin.x: 3.5; origin.y: 70; angle: win.hours * 30 }
            }
            Rectangle { // minute
                width: 4; height: 120; radius: 2; antialiasing: true
                x: orb.cx - width / 2; y: orb.cy - 106
                gradient: Gradient { GradientStop { position: 0; color: win.neonA } GradientStop { position: 1; color: win.neonB } }
                transform: Rotation { origin.x: 2; origin.y: 106; angle: win.mins * 6 }
            }
            Item { // sweeping second hand with glow tail
                anchors.fill: parent
                transform: Rotation { origin.x: orb.cx; origin.y: orb.cy; angle: win.secs * 6 }
                Rectangle {
                    width: 6; height: 136; radius: 3; antialiasing: true; opacity: 0.25
                    x: orb.cx - 3; y: orb.cy - 130; color: win.accent
                }
                Rectangle {
                    width: 2; height: 160; radius: 1; antialiasing: true
                    x: orb.cx - 1; y: orb.cy - 130; color: win.accent
                }
                Rectangle {
                    width: 10; height: 10; radius: 5; antialiasing: true
                    x: orb.cx - 5; y: orb.cy - 135; color: win.accent
                }
            }
            Rectangle {
                width: 14; height: 14; radius: 7; antialiasing: true
                x: orb.cx - 7; y: orb.cy - 7
                color: "#0b0d1c"; border.color: win.accent; border.width: 3
            }
            // glass highlight, clipped to the upper part of the circle
            Rectangle {
                width: orb.r * 1.5; height: orb.r * 0.9; radius: height / 2
                x: orb.cx - width / 2; y: 22
                opacity: 0.07
                gradient: Gradient { GradientStop { position: 0; color: "white" } GradientStop { position: 1; color: "transparent" } }
            }
        }
    }
}

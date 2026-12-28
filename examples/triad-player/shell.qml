// triad-player: a triangular now-playing widget for hyprshapes.
// Shape spec (must match tri and radius below):
//   poly:210 8,412 372,8 372 round:22
// Run: quickshell -p examples/triad-player/shell.qml
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

ShellRoot {
    FloatingWindow {
        id: win
        title: "hyprshapes-demo:triad-player"
        implicitWidth: 420
        implicitHeight: 380
        minimumSize: Qt.size(420, 380)
        maximumSize: Qt.size(420, 380)
        color: "transparent"

        // ---- geometry: keep in sync with the spec --------------------------
        readonly property var tri: [Qt.point(210, 8), Qt.point(412, 372), Qt.point(8, 372)]
        readonly property real radius: 22

        // ---- player (real MPRIS, or a demo when none is running) -----------
        readonly property var player: {
            const ps = Mpris.players.values;
            for (let i = 0; i < ps.length; i++)
                if (ps[i].isPlaying) return ps[i];
            return ps.length > 0 ? ps[0] : null;
        }
        readonly property bool demo: player === null
        property real demoPos: 47
        property bool demoPlaying: true
        property int demoTrack: 0
        readonly property var demoTracks: [
            { t: "Neon Geometry", a: "The Polygons", len: 214 },
            { t: "Three Sided Love", a: "Vertex & Edge", len: 187 },
            { t: "Pass-Through", a: "Input Region", len: 242 }
        ]

        readonly property bool playing: demo ? demoPlaying : player.isPlaying
        readonly property string trackTitle: demo ? demoTracks[demoTrack].t : (player.trackTitle || "Unknown track")
        readonly property string trackArtist: demo ? demoTracks[demoTrack].a : (player.trackArtist || player.identity || "")
        // a file or https only: plain http could reach a service on this machine
        readonly property string artUrl: {
            const url = demo ? "" : String(player.trackArtUrl || "");
            return /^(file|https):\/\//i.test(url) ? url : "";
        }
        property real pos: 0
        readonly property real len: demo ? demoTracks[demoTrack].len : (player.lengthSupported ? player.length : 0)
        readonly property real progress: len > 0 ? Math.max(0, Math.min(1, pos / len)) : 0

        function fmt(s) {
            if (!(s >= 0)) return "--:--";
            const m = Math.floor(s / 60), r = Math.floor(s % 60);
            return m + ":" + (r < 10 ? "0" : "") + r;
        }
        function toggle() { if (demo) demoPlaying = !demoPlaying; else if (player.canTogglePlaying) player.togglePlaying(); }
        function next() { if (demo) { demoTrack = (demoTrack + 1) % demoTracks.length; demoPos = 0; } else if (player.canGoNext) player.next(); }
        function prev() { if (demo) { demoTrack = (demoTrack + demoTracks.length - 1) % demoTracks.length; demoPos = 0; } else if (player.canGoPrevious) player.previous(); }

        // phase drives every animation; 30 fps repaint, paused when idle
        property real phase: 0
        property real pulse: playing ? 1 : 0
        Behavior on pulse { NumberAnimation { duration: 600; easing.type: Easing.InOutCubic } }

        Timer {
            interval: 33; running: true; repeat: true
            onTriggered: {
                win.phase += 0.033 * (0.25 + 0.75 * win.pulse);
                if (win.demo) {
                    if (win.demoPlaying) {
                        win.demoPos += 0.033;
                        if (win.demoPos >= win.demoTracks[win.demoTrack].len) win.next();
                    }
                    win.pos = win.demoPos;
                } else {
                    win.pos = win.player.positionSupported ? win.player.position : 0;
                }
                canvas.requestPaint();
            }
        }

        // ---- rounded-triangle outline (tangent arcs, as hyprshapes round:) -
        // Returns a closed polyline: 25 points per corner arc, apex arc first
        // (index 12 = apex), then bottom-right, bottom-left (clockwise).
        function outline() {
            const p = tri, n = p.length, out = [];
            const sub = (a, b) => Qt.point(a.x - b.x, a.y - b.y);
            const nrm = v => { const l = Math.hypot(v.x, v.y); return Qt.point(v.x / l, v.y / l); };
            for (let i = 0; i < n; i++) {
                const c = p[i], a = p[(i + n - 1) % n], b = p[(i + 1) % n];
                const u = nrm(sub(a, c)), v = nrm(sub(b, c));
                const ang = Math.acos(u.x * v.x + u.y * v.y);       // interior angle
                const ea = Math.hypot(a.x - c.x, a.y - c.y), eb = Math.hypot(b.x - c.x, b.y - c.y);
                // tangent length, at most half of each neighbouring edge
                let d = radius / Math.tan(ang / 2);
                d = Math.min(d, ea / 2, eb / 2);
                const r = d * Math.tan(ang / 2);
                const t1 = Qt.point(c.x + u.x * d, c.y + u.y * d);
                const t2 = Qt.point(c.x + v.x * d, c.y + v.y * d);
                const bis = nrm(Qt.point(u.x + v.x, u.y + v.y));
                const h = r / Math.sin(ang / 2);
                const o = Qt.point(c.x + bis.x * h, c.y + bis.y * h);
                let s = Math.atan2(t1.y - o.y, t1.x - o.x), e = Math.atan2(t2.y - o.y, t2.x - o.x);
                let de = e - s;
                while (de > Math.PI) de -= 2 * Math.PI;
                while (de < -Math.PI) de += 2 * Math.PI;
                const steps = 24;
                for (let k = 0; k <= steps; k++) {
                    const t = s + de * k / steps;
                    out.push(Qt.point(o.x + r * Math.cos(t), o.y + r * Math.sin(t)));
                }
            }
            return out;
        }
        readonly property var path: outline()
        readonly property real perimeter: {
            let L = 0;
            for (let i = 0; i < path.length; i++) {
                const a = path[i], b = path[(i + 1) % path.length];
                L += Math.hypot(b.x - a.x, b.y - a.y);
            }
            return L;
        }

        Canvas {
            id: canvas
            anchors.fill: parent
            antialiasing: true
            renderStrategy: Canvas.Cooperative
            property string art: win.artUrl
            onArtChanged: if (art !== "") loadImage(art)
            onImageLoaded: requestPaint()

            function trace(ctx) {
                const p = win.path;
                ctx.beginPath();
                ctx.moveTo(p[0].x, p[0].y);
                for (let i = 1; i < p.length; i++) ctx.lineTo(p[i].x, p[i].y);
                ctx.closePath();
            }

            onPaint: {
                const ctx = getContext("2d");
                const W = width, H = height, t = win.phase;
                ctx.reset();
                ctx.clearRect(0, 0, W, H);
                ctx.save();
                trace(ctx);
                ctx.clip();

                // base: deep glass
                const base = ctx.createLinearGradient(0, 0, 0, H);
                base.addColorStop(0, "#1a0b2e");
                base.addColorStop(1, "#05060f");
                ctx.fillStyle = base;
                ctx.fillRect(0, 0, W, H);

                // album art, if the player gives one
                if (art !== "" && isImageLoaded(art)) {
                    ctx.globalAlpha = 0.35;
                    ctx.drawImage(art, 0, 0, W, H);
                    ctx.globalAlpha = 1;
                }

                // drifting neon blobs ("album art" in demo mode)
                const blobs = [
                    { c: "rgba(255,46,151,0.55)", x: 0.5 + 0.30 * Math.cos(t * 0.7), y: 0.62 + 0.20 * Math.sin(t * 0.9), r: 0.55 },
                    { c: "rgba(0,229,255,0.45)", x: 0.5 + 0.32 * Math.cos(t * 0.5 + 2.1), y: 0.70 + 0.18 * Math.sin(t * 0.6 + 1.0), r: 0.50 },
                    { c: "rgba(140,82,255,0.50)", x: 0.5 + 0.20 * Math.sin(t * 0.8 + 4.0), y: 0.45 + 0.22 * Math.cos(t * 0.4), r: 0.45 }
                ];
                ctx.globalCompositeOperation = "lighter";
                for (const b of blobs) {
                    const g = ctx.createRadialGradient(b.x * W, b.y * H, 0, b.x * W, b.y * H, b.r * W);
                    g.addColorStop(0, b.c);
                    g.addColorStop(1, "rgba(0,0,0,0)");
                    ctx.fillStyle = g;
                    ctx.fillRect(0, 0, W, H);
                }
                ctx.globalCompositeOperation = "source-over";

                // concentric triangle ripples from the centroid, beating with playback
                const cx = 210, cy = 250.7;
                ctx.lineWidth = 1;
                for (let k = 0; k < 4; k++) {
                    const f = ((t * 0.35 + k / 4) % 1);
                    const s = 0.15 + f * 1.0;
                    ctx.strokeStyle = "rgba(255,255,255," + (0.10 * (1 - f) * (0.3 + 0.7 * win.pulse)) + ")";
                    ctx.beginPath();
                    for (let i = 0; i < 3; i++) {
                        const q = win.tri[i];
                        const x = cx + (q.x - cx) * s, y = cy + (q.y - cy) * s;
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                    ctx.closePath();
                    ctx.stroke();
                }

                // glass sheen across the top
                const sheen = ctx.createLinearGradient(0, 0, W, H);
                sheen.addColorStop(0, "rgba(255,255,255,0.10)");
                sheen.addColorStop(0.45, "rgba(255,255,255,0.0)");
                ctx.fillStyle = sheen;
                ctx.fillRect(0, 0, W, H);

                // progress edge: the outline itself, clipped so only the inner half shows
                trace(ctx);
                ctx.lineWidth = 6;
                ctx.strokeStyle = "rgba(255,255,255,0.08)";
                ctx.stroke();

                const p = win.path, goal = win.progress * win.perimeter;
                if (goal > 0) {
                    const pg = ctx.createLinearGradient(0, H, W, 0);
                    pg.addColorStop(0, "#00e5ff");
                    pg.addColorStop(0.5, "#8c52ff");
                    pg.addColorStop(1, "#ff2e97");
                    ctx.strokeStyle = pg;
                    ctx.lineWidth = 8;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    // start at the apex arc's middle, run clockwise
                    const start = 12;
                    ctx.beginPath();
                    ctx.moveTo(p[start].x, p[start].y);
                    let L = 0, i = start, head = p[start];
                    while (L < goal) {
                        const a = p[i % p.length], b = p[(i + 1) % p.length];
                        const seg = Math.hypot(b.x - a.x, b.y - a.y);
                        if (L + seg >= goal) {
                            const f = (goal - L) / seg;
                            head = Qt.point(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f);
                            ctx.lineTo(head.x, head.y);
                            break;
                        }
                        ctx.lineTo(b.x, b.y);
                        head = b; L += seg; i++;
                    }
                    ctx.stroke();
                    // glowing head
                    const hg = ctx.createRadialGradient(head.x, head.y, 0, head.x, head.y, 18);
                    hg.addColorStop(0, "rgba(255,255,255,0.9)");
                    hg.addColorStop(0.3, "rgba(255,46,151,0.5)");
                    hg.addColorStop(1, "rgba(255,46,151,0)");
                    ctx.fillStyle = hg;
                    ctx.fillRect(head.x - 18, head.y - 18, 36, 36);
                }
                ctx.restore();
            }
        }

        // ---- text ----------------------------------------------------------
        // Plain text: a web page can name its own track, and Qt would fetch
        // the pictures of a name that is markup.
        Text {
            id: badge
            x: 0; width: parent.width; y: 112
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: win.demo ? "DEMO" : (win.player.identity || "MPRIS").toUpperCase()
            color: "#00e5ff"; opacity: 0.8
            font { family: "monospace"; pixelSize: 10; letterSpacing: 3 }
        }
        Text {
            x: 110; width: 200; y: 140
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: win.trackTitle
            color: "white"
            font { family: "sans-serif"; pixelSize: 19; weight: Font.DemiBold }
        }
        Text {
            x: 95; width: 230; y: 168
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: win.trackArtist
            color: "#d8c8ff"; opacity: 0.75
            font { family: "sans-serif"; pixelSize: 13 }
        }
        Text {
            x: 0; width: parent.width; y: 336
            horizontalAlignment: Text.AlignHCenter
            text: win.fmt(win.pos) + "  /  " + win.fmt(win.len > 0 ? win.len : NaN)
            color: "white"; opacity: 0.6
            font { family: "monospace"; pixelSize: 12 }
        }

        // ---- buttons -------------------------------------------------------
        component GlyphButton: Item {
            id: btn
            property real size: 44
            property string kind: "next"     // next | prev | play | pause
            signal clicked()
            width: size; height: size
            scale: ma.pressed ? 0.9 : (ma.containsMouse ? 1.08 : 1)
            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: ma.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                border.color: Qt.rgba(1, 1, 1, 0.25); border.width: 1
                antialiasing: true
            }
            Canvas {
                anchors.fill: parent
                antialiasing: true
                property string k: btn.kind
                onKChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"), s = width;
                    c.reset();
                    c.fillStyle = "white";
                    const tri = (x0, dir) => {
                        c.beginPath();
                        c.moveTo(x0, s * 0.32); c.lineTo(x0 + dir * s * 0.22, s * 0.5); c.lineTo(x0, s * 0.68);
                        c.closePath(); c.fill();
                    };
                    if (k === "play") { tri(s * 0.40, 1); }
                    else if (k === "pause") { c.fillRect(s * 0.36, s * 0.32, s * 0.09, s * 0.36); c.fillRect(s * 0.55, s * 0.32, s * 0.09, s * 0.36); }
                    else if (k === "next") { tri(s * 0.30, 1); tri(s * 0.50, 1); }
                    else { tri(s * 0.70, -1); tri(s * 0.50, -1); }
                }
            }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: btn.clicked() }
        }

        // play/pause at the centroid, with a breathing halo
        Rectangle {
            x: 210 - width / 2; y: 251 - height / 2
            width: 96 + 10 * Math.sin(win.phase * 3) * win.pulse; height: width; radius: width / 2
            color: "transparent"; antialiasing: true
            border.color: Qt.rgba(1, 0.18, 0.59, 0.35 * win.pulse + 0.1); border.width: 2
        }
        GlyphButton {
            size: 72; x: 210 - size / 2; y: 251 - size / 2
            kind: win.playing ? "pause" : "play"
            onClicked: win.toggle()
        }
        GlyphButton { size: 44; x: 62; y: 300; kind: "prev"; onClicked: win.prev() }
        GlyphButton { size: 44; x: 314; y: 300; kind: "next"; onClicked: win.next() }
    }
}

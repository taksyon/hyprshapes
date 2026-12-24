// hex-hive: a honeycomb system monitor for hyprshapes.
//
// One 400x380 window. Seven pointy-top hexagons (circumradius 60, half
// width 52, ~36 px gaps: poly: bounding boxes may not overlap) drawn with the same integer vertices and the same
// corner rounding (round:10) as the hyprshapes spec in hyprland.lua, so the
// plugin's border and shadow sit exactly on the painted edge. Everything
// between the cells is transparent; with hyprshapes input=1 the pointer
// passes through the gaps.
//
// Run: quickshell -p examples/hex-hive/shell.qml

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    // ---- geometry (must match hyprland.lua) ----
    readonly property int hexR: 60      // centre to top/bottom vertex
    readonly property int hexA: 52      // centre to vertical edge
    readonly property real cornerR: 10  // spec: round:10
    // A 120 degree corner turns 60 degrees: the arc takes r*tan(30) of each edge.
    readonly property real cornerT: cornerR * Math.tan(Math.PI / 6)

    // ---- palette ----
    readonly property color bgA: "#e6121426"
    readonly property color bgB: "#e60a0b16"
    readonly property string fontSans: "sans-serif"
    readonly property string fontMono: "monospace"

    // ---- live data ----
    property real cpu: 0          // 0..1
    property real mem: 0          // 0..1
    property real memUsedGiB: 0
    property real temp: -1        // deg C, -1 = unknown
    property int battery: -1      // percent, -1 = none
    property string batteryState: ""
    property real netRx: 0        // bytes/s
    property real netTx: 0
    property real load1: 0
    property int cores: 1
    property real uptime: 0

    property var _cpuPrev: null
    property var _netPrev: null
    property real _netT: 0

    function fmtRate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s";
        if (b >= 1024) return (b / 1024).toFixed(0) + " kB/s";
        return b.toFixed(0) + " B/s";
    }
    function fmtUptime(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return d > 0 ? d + "d " + h + "h" : h + "h " + (m < 10 ? "0" : "") + m + "m";
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        onLoaded: {
            const lines = text().split("\n");
            const f = lines[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + (f[4] || 0);
            const total = f.reduce((a, b) => a + b, 0);
            if (root._cpuPrev) {
                const dt = total - root._cpuPrev.total;
                if (dt > 0) root.cpu = Math.max(0, Math.min(1, 1 - (idle - root._cpuPrev.idle) / dt));
            }
            root._cpuPrev = { idle: idle, total: total };
            root.cores = Math.max(1, lines.filter(l => /^cpu\d+ /.test(l)).length);
        }
    }
    FileView {
        id: memFile
        path: "/proc/meminfo"
        onLoaded: {
            const kv = {};
            for (const l of text().split("\n")) {
                const m = l.match(/^(\w+):\s+(\d+)/);
                if (m) kv[m[1]] = Number(m[2]);
            }
            if (kv.MemTotal) {
                const used = kv.MemTotal - (kv.MemAvailable ?? kv.MemFree);
                root.mem = used / kv.MemTotal;
                root.memUsedGiB = used / 1048576;
            }
        }
    }
    FileView {
        id: tempFile
        path: "/sys/class/thermal/thermal_zone0/temp"
        printErrors: false
        onLoaded: root.temp = Number(text().trim()) / 1000
        onLoadFailed: root.temp = -1
    }
    FileView {
        id: batFile
        path: "/sys/class/power_supply/BAT0/capacity"
        printErrors: false
        onLoaded: root.battery = parseInt(text())
        onLoadFailed: root.battery = -1
    }
    FileView {
        id: batStatus
        path: "/sys/class/power_supply/BAT0/status"
        printErrors: false
        onLoaded: root.batteryState = text().trim()
        onLoadFailed: root.batteryState = ""
    }
    FileView {
        id: netFile
        path: "/proc/net/dev"
        onLoaded: {
            let rx = 0, tx = 0;
            for (const l of text().split("\n").slice(2)) {
                const m = l.trim().match(/^([^:]+):\s*(.*)$/);
                if (!m || m[1] === "lo") continue;
                const f = m[2].split(/\s+/).map(Number);
                rx += f[0]; tx += f[8];
            }
            const now = Date.now() / 1000;
            if (root._netPrev) {
                const dt = now - root._netT;
                if (dt > 0) {
                    root.netRx = Math.max(0, (rx - root._netPrev.rx) / dt);
                    root.netTx = Math.max(0, (tx - root._netPrev.tx) / dt);
                }
            }
            root._netPrev = { rx: rx, tx: tx };
            root._netT = now;
        }
    }
    FileView {
        id: loadFile
        path: "/proc/loadavg"
        onLoaded: root.load1 = Number(text().split(" ")[0])
    }
    FileView {
        id: upFile
        path: "/proc/uptime"
        onLoaded: root.uptime = Number(text().split(" ")[0])
    }

    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            for (const f of [statFile, memFile, tempFile, batFile, batStatus, netFile, loadFile, upFile])
                f.reload();
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // ---- the hexagon path (pointy top, rounded corners), local coords ----
    function hexPath(cx, cy) {
        const R = hexR, A = hexA, t = cornerT, r = cornerR;
        const v = [[cx, cy - R], [cx + A, cy - R / 2], [cx + A, cy + R / 2],
                   [cx, cy + R], [cx - A, cy + R / 2], [cx - A, cy - R / 2]];
        const n = v.length;
        const pt = (a, b, d) => {
            const dx = b[0] - a[0], dy = b[1] - a[1], L = Math.hypot(dx, dy);
            return [a[0] + dx / L * d, a[1] + dy / L * d];
        };
        let s = "";
        for (let i = 0; i < n; i++) {
            const prev = v[(i + n - 1) % n], cur = v[i], next = v[(i + 1) % n];
            const p1 = pt(cur, prev, t), p2 = pt(cur, next, t);
            s += (i === 0 ? "M " : "L ") + p1[0] + " " + p1[1] + " ";
            s += "A " + r + " " + r + " 0 0 1 " + p2[0] + " " + p2[1] + " ";
        }
        return s + "Z";
    }

    component Cell: Item {
        id: cell
        // centre in window coordinates
        property int cx
        property int cy
        property color accent: "#00e5ff"
        property color accent2: "#7c4dff"
        property string label
        property string value
        property string sub
        property real level: -1          // 0..1 gauge, -1 = no gauge
        property bool big: false
        readonly property bool hot: hover.hovered

        x: cx - root.hexA
        y: cy - root.hexR
        width: root.hexA * 2
        height: root.hexR * 2

        property real shownLevel: Math.max(0, level)
        Behavior on shownLevel { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

        property real glow: hot ? 1 : 0
        Behavior on glow { NumberAnimation { duration: 220; easing.type: Easing.OutQuad } }

        Shape {
            id: body
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            containsMode: Shape.FillContains

            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: cell.width; y2: cell.height
                    GradientStop { position: 0; color: Qt.tint(root.bgA, Qt.rgba(cell.accent.r, cell.accent.g, cell.accent.b, 0.10 + 0.12 * cell.glow)) }
                    GradientStop { position: 1; color: Qt.tint(root.bgB, Qt.rgba(cell.accent2.r, cell.accent2.g, cell.accent2.b, 0.08 + 0.10 * cell.glow)) }
                }
                PathSvg { path: root.hexPath(root.hexA, root.hexR) }
            }
            // a soft inner light from the top, like glass
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: cell.height * 0.55
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.07) }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
                }
                PathSvg { path: root.hexPath(root.hexA, root.hexR) }
            }
            // gauge track + value arc
            ShapePath {
                strokeWidth: cell.level >= 0 ? 4 : 0
                strokeColor: Qt.rgba(1, 1, 1, 0.07)
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: root.hexA; centerY: root.hexR; radiusX: 38; radiusY: 38; startAngle: 135; sweepAngle: 270 }
            }
            ShapePath {
                strokeWidth: cell.level >= 0 ? 4 : 0
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                strokeColor: cell.shownLevel > 0.85 ? "#ff4d8d" : cell.accent
                PathAngleArc {
                    centerX: root.hexA; centerY: root.hexR; radiusX: 38; radiusY: 38
                    startAngle: 135; sweepAngle: Math.max(0.5, 270 * cell.shownLevel)
                }
            }

            HoverHandler { id: hover }
        }

        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: cell.level >= 0 ? 2 : 0
            spacing: 1
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: cell.label
                color: Qt.lighter(cell.accent, 1.15)
                font { family: root.fontSans; pixelSize: 9; letterSpacing: 2; weight: Font.DemiBold }
                opacity: 0.85
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: cell.value
                color: "#f2f4ff"
                font { family: root.fontSans; pixelSize: cell.big ? 26 : 19; weight: Font.Bold }
                style: Text.Outline
                styleColor: Qt.rgba(cell.accent.r, cell.accent.g, cell.accent.b, 0.25 + 0.35 * cell.glow)
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: cell.sub
                visible: text.length > 0
                color: "#8a90b8"
                font { family: root.fontMono; pixelSize: 9 }
            }
        }
    }

    FloatingWindow {
        id: win
        title: "hyprshapes-demo:hex-hive"
        color: "transparent"
        implicitWidth: 400
        implicitHeight: 380
        minimumSize: Qt.size(400, 380)
        maximumSize: Qt.size(400, 380)

        Item {
            anchors.fill: parent

            // centre: clock, with a seconds ring
            Cell {
                cx: 200; cy: 190
                big: true
                accent: "#00e5ff"; accent2: "#ff2bd6"
                label: "TIME"
                value: Qt.formatDateTime(clock.date, "HH:mm")
                sub: Qt.formatDateTime(clock.date, "ddd d MMM")
                level: clock.seconds / 59
            }
            Cell {
                cx: 130; cy: 68
                accent: "#00e5ff"; accent2: "#2979ff"
                label: "CPU"
                value: Math.round(root.cpu * 100) + "%"
                sub: root.cores + " threads"
                level: root.cpu
            }
            Cell {
                cx: 270; cy: 68
                accent: "#b388ff"; accent2: "#ff2bd6"
                label: "MEMORY"
                value: Math.round(root.mem * 100) + "%"
                sub: root.memUsedGiB.toFixed(1) + " GiB"
                level: root.mem
            }
            Cell {
                cx: 340; cy: 190
                accent: "#ff9e40"; accent2: "#ff2b6a"
                label: "TEMP"
                value: root.temp < 0 ? "--" : Math.round(root.temp) + "°"
                sub: "zone0"
                level: root.temp < 0 ? 0 : Math.min(1, Math.max(0, (root.temp - 25) / 75))
            }
            Cell {
                cx: 270; cy: 312
                accent: "#69f0ae"; accent2: "#00bfa5"
                label: "BATTERY"
                value: root.battery < 0 ? "AC" : root.battery + "%"
                sub: root.battery < 0 ? "no battery" : root.batteryState.toLowerCase()
                level: root.battery < 0 ? 1 : root.battery / 100
            }
            Cell {
                cx: 130; cy: 312
                accent: "#40c4ff"; accent2: "#7c4dff"
                label: "NETWORK"
                value: "↓ " + root.fmtRate(root.netRx)
                sub: "↑ " + root.fmtRate(root.netTx)
                level: Math.min(1, Math.log10(1 + root.netRx) / 8) // log scale, 100 MB/s = full
            }
            Cell {
                cx: 60; cy: 190
                accent: "#ffd740"; accent2: "#ff6e40"
                label: "LOAD"
                value: root.load1.toFixed(2)
                sub: "up " + root.fmtUptime(root.uptime)
                level: Math.min(1, root.load1 / root.cores)
            }
        }
    }
}

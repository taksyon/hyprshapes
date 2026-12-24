// hyprshapes demo: a chamfered sci-fi control plate.
// The outline is a union of rectangles (plate + three tabs + a side grip)
// with 45-degree cut corners. The spec in hyprland.lua describes exactly the
// polygon drawn below; everything outside it is transparent.
//
// Run: quickshell -p examples/cut-plate/shell.qml
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    // ---- geometry: keep in sync with the spec in hyprland.lua ----------
    // rects:0,40,720,440;24,0,150,40;186,0,150,40;348,0,150,40;720,180,40,120 cut:14
    readonly property int cutN: 14
    readonly property var outline: [
        // plate top-left: its top edge (0..24) is only 24 px, and a cut takes
        // at most half an edge, so the plugin cuts 12 px there, not 14
        Qt.point(0, 52), Qt.point(12, 40),
        Qt.point(24, 40), Qt.point(24, 14), Qt.point(38, 0), Qt.point(160, 0), Qt.point(174, 14), Qt.point(174, 40),
        Qt.point(186, 40), Qt.point(186, 14), Qt.point(200, 0), Qt.point(322, 0), Qt.point(336, 14), Qt.point(336, 40),
        Qt.point(348, 40), Qt.point(348, 14), Qt.point(362, 0), Qt.point(484, 0), Qt.point(498, 14), Qt.point(498, 40),
        Qt.point(706, 40), Qt.point(720, 54),
        Qt.point(720, 180), Qt.point(746, 180), Qt.point(760, 194), Qt.point(760, 286), Qt.point(746, 300), Qt.point(720, 300),
        Qt.point(720, 466), Qt.point(706, 480), Qt.point(14, 480), Qt.point(0, 466), Qt.point(0, 52)
    ]
    readonly property var tabs: [
        { x: 24, name: "SYS" }, { x: 186, name: "LAUNCH" }, { x: 348, name: "NET" }
    ]

    // palette
    readonly property color cyan: "#29f0ff"
    readonly property color magenta: "#ff3dd8"
    readonly property color ink: "#d8f6ff"
    readonly property color dim: "#5f8a9a"

    property int page: 1
    property real load1: 0
    property real load5: 0
    property real load15: 0
    property real memUsed: 0
    property string upTime: "--"
    property string host: "localhost"

    readonly property var apps: [
        { name: "Terminal", hint: "foot", cmd: "foot" },
        { name: "Browser", hint: "firefox", cmd: "firefox" },
        { name: "Files", hint: "xdg-open ~", cmd: "xdg-open \"$HOME\"" },
        { name: "Editor", hint: "$EDITOR in foot", cmd: "foot -e \"${EDITOR:-vi}\"" },
        { name: "Monitor", hint: "btop in foot", cmd: "foot -e btop" },
        { name: "Lock", hint: "hyprlock", cmd: "hyprlock" }
    ]

    SystemClock { id: clock; precision: SystemClock.Seconds }

    Process {
        id: stats
        command: ["sh", "-c", "cat /proc/loadavg; awk '/MemTotal/{t=$2}/MemAvailable/{a=$2}END{print (t-a)/t}' /proc/meminfo; cut -d. -f1 /proc/uptime; cat /proc/sys/kernel/hostname"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n");
                const la = (l[0] || "").split(" ");
                root.load1 = parseFloat(la[0]) || 0;
                root.load5 = parseFloat(la[1]) || 0;
                root.load15 = parseFloat(la[2]) || 0;
                root.memUsed = parseFloat(l[1]) || 0;
                const s = parseInt(l[2]) || 0;
                root.upTime = Math.floor(s / 86400) + "d " + Math.floor(s % 86400 / 3600) + "h " + Math.floor(s % 3600 / 60) + "m";
                if (l[3]) root.host = l[3];
            }
        }
    }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: stats.running = true }

    FloatingWindow {
        id: win
        title: "hyprshapes-demo:cut-plate"
        color: "transparent"
        implicitWidth: 760
        implicitHeight: 480
        minimumSize: Qt.size(760, 480)
        maximumSize: Qt.size(760, 480)

        Item {
            id: canvas
            width: 760
            height: 480

            property real sweep: 0
            NumberAnimation on sweep { from: -0.6; to: 1.6; duration: 5200; loops: Animation.Infinite; easing.type: Easing.InOutSine }

            // The plate itself: exactly the outline, nothing outside it.
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0; x2: 760; y2: 480
                        GradientStop { position: 0.0; color: "#e6101a2e" }
                        GradientStop { position: Math.max(0, Math.min(1, canvas.sweep - 0.08)); color: "#e60b1424" }
                        GradientStop { position: Math.max(0, Math.min(1, canvas.sweep)); color: "#f0173452" }
                        GradientStop { position: Math.max(0, Math.min(1, canvas.sweep + 0.08)); color: "#e60b1424" }
                        GradientStop { position: 1.0; color: "#e6160c26" }
                    }
                    PathPolyline { path: root.outline }
                }
                // a hairline just inside the plugin's border, same polygon
                ShapePath {
                    fillColor: "transparent"
                    strokeWidth: 1
                    strokeColor: Qt.rgba(0.16, 0.94, 1, 0.22)
                    joinStyle: ShapePath.MiterJoin
                    PathPolyline { path: root.outline.map(p => Qt.point(p.x + (p.x < 380 ? 0.5 : -0.5), p.y + (p.y < 240 ? 0.5 : -0.5))) }
                }
            }

            // ---- tabs -------------------------------------------------
            Repeater {
                model: root.tabs
                delegate: Item {
                    required property var modelData
                    required property int index
                    x: modelData.x; y: 0; width: 150; height: 40
                    readonly property bool active: root.page === index
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 20; rightMargin: 20; bottomMargin: 6 }
                        height: 2; radius: 1
                        color: parent.active ? root.cyan : "transparent"
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: modelData.name
                        font { family: "monospace"; pixelSize: 13; bold: true; letterSpacing: 3 }
                        color: parent.active ? root.cyan : (ma.containsMouse ? root.ink : root.dim)
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: root.page = index }
                }
            }

            // ---- side grip: close --------------------------------------
            Item {
                x: 720; y: 180; width: 40; height: 120
                Text {
                    anchors.centerIn: parent
                    rotation: 90
                    text: "EXIT"
                    font { family: "monospace"; pixelSize: 12; bold: true; letterSpacing: 4 }
                    color: gma.containsMouse ? root.magenta : root.dim
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
                MouseArea { id: gma; anchors.fill: parent; hoverEnabled: true; onClicked: Qt.quit() }
            }

            // ---- plate body (inset well inside the outline) -------------
            Item {
                id: body
                x: 28; y: 64; width: 664; height: 392
                clip: true

                // header line
                Text {
                    text: "HYPRSHAPES // " + root.host.toUpperCase()
                    font { family: "monospace"; pixelSize: 12; letterSpacing: 2 }
                    color: root.dim
                }
                Text {
                    anchors.right: parent.right
                    text: Qt.formatDateTime(clock.date, "hh:mm:ss")
                    font { family: "monospace"; pixelSize: 22; bold: true }
                    color: root.cyan
                }
                Rectangle {
                    y: 34; width: parent.width; height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: root.cyan }
                        GradientStop { position: 0.6; color: Qt.rgba(1, 0.24, 0.85, 0.5) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }

                // moving scanline
                Rectangle {
                    width: parent.width; height: 60
                    y: (canvas.sweep + 0.6) / 2.2 * (parent.height + 60) - 60
                    opacity: 0.10
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: root.cyan }
                    }
                }

                // pages
                Item {
                    id: pages
                    y: 52; width: parent.width; height: parent.height - 52

                    // SYS
                    Column {
                        visible: opacity > 0
                        opacity: root.page === 0 ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 220 } }
                        spacing: 18
                        width: parent.width
                        Repeater {
                            model: [
                                { k: "LOAD 1M", v: root.load1, s: root.load1.toFixed(2) },
                                { k: "LOAD 5M", v: root.load5, s: root.load5.toFixed(2) },
                                { k: "LOAD 15M", v: root.load15, s: root.load15.toFixed(2) },
                                { k: "MEMORY", v: root.memUsed * 8, s: Math.round(root.memUsed * 100) + "%" }
                            ]
                            delegate: Item {
                                required property var modelData
                                width: pages.width; height: 40
                                Text { text: modelData.k; color: root.dim; font { family: "monospace"; pixelSize: 12; letterSpacing: 2 } }
                                Text { anchors.right: parent.right; text: modelData.s; color: root.ink; font { family: "monospace"; pixelSize: 14; bold: true } }
                                Rectangle { y: 24; width: parent.width; height: 8; color: "#14263a" }
                                Rectangle {
                                    y: 24; height: 8
                                    width: parent.width * Math.min(1, modelData.v / 8)
                                    Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: root.cyan }
                                        GradientStop { position: 1; color: root.magenta }
                                    }
                                }
                            }
                        }
                        Text { text: "UPTIME  " + root.upTime; color: root.dim; font { family: "monospace"; pixelSize: 12; letterSpacing: 2 } }
                    }

                    // LAUNCH
                    Grid {
                        visible: opacity > 0
                        opacity: root.page === 1 ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 220 } }
                        columns: 2; columnSpacing: 16; rowSpacing: 14
                        Repeater {
                            model: root.apps
                            delegate: Item {
                                id: tile
                                required property var modelData
                                required property int index
                                width: (pages.width - 16) / 2; height: 92
                                Shape {
                                    anchors.fill: parent
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        strokeWidth: 1
                                        strokeColor: tma.containsMouse ? root.cyan : "#244a5c"
                                        fillColor: tma.containsMouse ? "#2229f0ff" : "#0c1a2a"
                                        PathPolyline {
                                            path: [Qt.point(10, 0.5), Qt.point(tile.width - 0.5, 0.5), Qt.point(tile.width - 0.5, tile.height - 10),
                                                   Qt.point(tile.width - 10, tile.height - 0.5), Qt.point(0.5, tile.height - 0.5), Qt.point(0.5, 10), Qt.point(10, 0.5)]
                                        }
                                    }
                                }
                                Text {
                                    x: 18; y: 16
                                    text: ("0" + (tile.index + 1)).slice(-2)
                                    color: root.magenta
                                    font { family: "monospace"; pixelSize: 12; bold: true }
                                }
                                Text {
                                    x: 18; y: 34
                                    text: tile.modelData.name
                                    color: root.ink
                                    font { family: "sans-serif"; pixelSize: 20; weight: Font.DemiBold }
                                }
                                Text {
                                    x: 18; y: 62
                                    text: tile.modelData.hint
                                    color: root.dim
                                    font { family: "monospace"; pixelSize: 11 }
                                }
                                MouseArea {
                                    id: tma
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached(["sh", "-c", tile.modelData.cmd])
                                }
                            }
                        }
                    }

                    // NET
                    Column {
                        visible: opacity > 0
                        opacity: root.page === 2 ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 220 } }
                        spacing: 8
                        Text { text: "SHAPE SPEC"; color: root.dim; font { family: "monospace"; pixelSize: 12; letterSpacing: 2 } }
                        Text {
                            width: pages.width; wrapMode: Text.WrapAnywhere
                            text: "rects:0,40,720,440;24,0,150,40;186,0,150,40;\n348,0,150,40;720,180,40,120 cut:14"
                            color: root.cyan
                            font { family: "monospace"; pixelSize: 14 }
                        }
                        Item { width: 1; height: 12 }
                        Text {
                            width: pages.width; wrapMode: Text.WordWrap
                            text: "Five rectangles, one outline. The compositor draws the border and shadow along the chamfered edge; this window just paints inside it and stays transparent everywhere else."
                            color: root.ink
                            font { family: "sans-serif"; pixelSize: 14 }
                            lineHeight: 1.3
                        }
                    }
                }
            }
        }
    }
}

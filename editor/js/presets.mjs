// editor/js/presets.mjs
// The shapes to start from: plain ones, then those of examples/ (kept the
// same as their hyprland.lua by tests/editor/model_test.mjs).
export const PLAIN = [
    { name: "Cut corners", spec: "rect cut:14", w: 420, h: 300 },
    { name: "Round corners", spec: "rect round:28", w: 420, h: 300 },
    { name: "Tabbed plate", spec: "rects:0,36,-0,-0;24,0,120,36;156,0,120,36 cut:12/4", w: 480, h: 320 },
    { name: "Notched", spec: "rect | hole:35%,0,30%,22% round:18/14", w: 420, h: 300 },
    { name: "Arrow", spec: "poly:0 0,-60 0,-0 50%,-60 -0,0 -0,48 50% round:12", w: 460, h: 220 },
    { name: "Ring", spec: "ellipse | hole:32%,32%,36%,36%", w: 340, h: 340 }
];

export const EXAMPLES = [
    { name: "Orb clock", dir: "orb-clock", spec: "ellipse", w: 360, h: 360 },
    { name: "Triangle player", dir: "triad-player", spec: "poly:210 8,412 372,8 372 round:22", w: 420, h: 380 },
    { name: "Cross d-pad", dir: "cross-dpad", spec: "cross:30%,30% cut:18/8", w: 320, h: 320 },
    { name: "Hexagon hive", dir: "hex-hive", spec: "poly:200 130,252 160,252 220,200 250,148 220,148 160 | poly:130 8,182 38,182 98,130 128,78 98,78 38 | poly:270 8,322 38,322 98,270 128,218 98,218 38 | poly:340 130,392 160,392 220,340 250,288 220,288 160 | poly:270 252,322 282,322 342,270 372,218 342,218 282 | poly:130 252,182 282,182 342,130 372,78 342,78 282 | poly:60 130,112 160,112 220,60 250,8 220,8 160 round:10", w: 400, h: 380 },
    { name: "Speech bubble", dir: "speech-bubble", spec: "poly:0 0,440 0,440 168,108 168,30 216,60 168,0 168 round:22/10", w: 440, h: 220 },
    { name: "Launcher plate", dir: "cut-plate", spec: "rects:0,40,720,440;24,0,150,40;186,0,150,40;348,0,150,40;720,180,40,120 cut:14", w: 760, h: 480 }
];

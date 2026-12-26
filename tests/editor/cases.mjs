// tests/editor/cases.mjs
// The specs, sizes and input regions compare.mjs tries: every spec in the
// README and the examples, one or more of each way a spec can be wrong, and
// a few thousand made up from a fixed seed.

function random(seed) {
    // mulberry32: the same numbers every run
    return () => {
        seed = (seed + 0x6d2b79f5) | 0;
        let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
}

export const WRITTEN = [
    // the README, the examples, src's own tests
    "rect", "ellipse", "input", "off", "rect cut:14", "rect round:22", "cross:60%,40% cut:12", "cross:30%,30% cut:18/8",
    "rects:0,40,720,440;24,0,150,40;186,0,150,40;348,0,150,40;720,180,40,120 cut:14",
    "poly:210 8,412 372,8 372 round:22", "poly:0 0,440 0,440 168,108 168,30 216,60 168,0 168 round:22/10",
    "rects:0,0,440,168 | ellipse:54,176,26,20 | ellipse:30,200,16,16 round:22/10", "ellipse:90,90,300,300",
    "poly:200 130,252 160,252 220,200 250,148 220,148 160 | poly:130 8,182 38,182 98,130 128,78 98,78 38 | poly:270 8,322 38,322 98,270 128,218 98,218 38 round:10",
    "poly:0 40%,100% 50%,0 60% round:30", "rects:0,0,10,300;0,290,300,10 round:40", "poly:50% 0,100% 100%,0 100%",
    "poly:-0 0,0 0,0 -0", "rect | hole:25%,25%,50%,50%", "ellipse | hole:40%,40%,20%,20%", "ellipse | hole:0,0,10,10",
    "rects:10,10,-10,-10;-30,-30,30,30 round:8/4 nodraw", "rects:0,0,50%,50%;50%,50%,50%,50% cut:9", "input cut:6", "input nodraw debug",
    "rects:0,0,10,10;20,0,10,10;40,0,10,10;60,0,10,10;80,0,10,10;100,0,10,10;120,0,10,10;140,0,10,10;160,0,10,10",
    "poly:0 0,100 0,100 0,100 100,0 100,0 0", "poly:0 0,50 0,100 0,100 100,0 100 cut:20", "rect debug", "rect nodraw cut:3/9",
    "rects:0,0,0,0", "rects:5,5,-900,20", "poly:0 0,1 1,2 2", "poly:900000 0,900001 0,900000 1", "ellipse:0,0,0,40", "rect round:0", "rect cut:0/5",
    "rect round:1e3", "rect round:0.5", "rects:.5,.5,10.5,10.5", "rects:1.,1,20,20", "rects:0,0,1e2,1E+2", "ellipse round:9",
    "ellipse:0,0,40,40 | ellipse:40,0,40,40", "ellipse:0,0,40,40 | ellipse:39,0,40,40", "rect | ellipse", "rects:0,0,20,20 | ellipse:30,30,20,20 | hole:32,32,4,4",
    "hole:5,5,5,5 | rect", "rect | hole:0,0,-0,-0",
    // lenient spacing
    "  rect   cut:14  ", "rects: 0 , 0 , 50% , -0 ; 5,5,5,5 ", "poly:0  0, 100\t0 ,50 100", "rect\tcut:5", "rect |\n hole:1,1,5,5", "rect\ncut:5",
    // refused
    "", " ", "|", "rect |", "| rect", "cut:5", "nodraw", "rect cut:", "rect cut:-4", "rect cut:4/", "rect cut:4/x", "rect cut:4%", "rect cut:4 round:4", "rect cut:4 cut:4",
    "rect cut:4 | rect", "rect nodraw | rect", "off nodraw", "off | rect", "off off", "hole:1,1,1,1", "circle", "Rect", "rect:1", "rects:", "rects:1,2,3", "rects:1,2,3,4;",
    "rects:1,2,3,x", "rects:1,2,3,+4", "rects:1,2,3,4 px", "rects:1,2,--3,4", "rects:1,2,3%%,4", "rects:1,2,%,4", "rects:1,2,-,4", "rects:1,2,- 3,4", "rects:1,2,3 %,4",
    "rects:1,2,1e7,4", "rects:1,2,1e400,4", "rects:1,2,1e-400,4", "rects:1,2,0e-400,4", "rects:1,2,1e-300,4", "rects:1,2,0x10,4", "rects:1,2,inf,4", "rects:1,2,nan,4", "rects:1,2,1e,4",
    "rects:1,2,.,4", "rects:1,2,1.2.3,4", "hole:1,2,3", "hole: 1,2,3 ", "ellipse:", "ellipse:1,2,3", "poly:", "poly:0 0,1 1", "poly:0 0,1 1,2", "poly:0 0,1 1,2 a", "poly:0 0,1 1,2 3 4",
    "poly:0,0 1,1 2,2", "cross:", "cross:1", "cross:1,2,3", "cross:-1,2", "cross:1,-2%", "rects:\u00e9,1,2,3", "\u2603",
    Array(16).fill("rect").join(" | "), Array(17).fill("rect").join(" | "),
    "rects:" + Array(32).fill("1,1,9,9").join(";"), "rects:" + Array(33).fill("1,1,9,9").join(";"),
    "rects:" + Array.from({ length: 32 }, (_, i) => i * 7 + "," + i * 5 + ",9,9").join(";") + " round:2",
    "rects:" + Array.from({ length: 20 }, (_, i) => i * 7 + "," + i * 5 + ",9,9").join(";") + " | rects:" + Array.from({ length: 20 }, (_, i) => i * 7 + ",80,3,9").join(";"),
    "poly:" + Array.from({ length: 64 }, (_, i) => i + " " + (i * i) % 97).join(","), "poly:" + Array.from({ length: 65 }, (_, i) => i + " " + (i * i) % 97).join(","),
    "rect" + " ".repeat(4092), "rects:" + "0".repeat(4090) + ",1,1,1", "rects:" + "\u00e9".repeat(2050) + ",1,1,1",
    // curves past the segment limit: made coarser
    Array.from({ length: 8 }, (_, i) => "ellipse:" + i * 12.5 + "%,0,12.5%,100%").join(" | "),
    "poly:" + Array.from({ length: 60 }, (_, i) => (50 + (i % 2 ? 50 : 30) * Math.cos(i / 30 * Math.PI)).toFixed(3) + "% " + (50 + (i % 2 ? 50 : 30) * Math.sin(i / 30 * Math.PI)).toFixed(3) + "%").join(",") + " round:40/40"
];

export const SIZES = [
    [400, 300], [320, 320], [760, 480], [1, 1], [37, 1200], [2880, 1800], [401.25, 299.5], [0, 100], [100, -5]
];

const REGIONS = [null, [], [[0, 0, 100, 40], [30, 30, 80, 200]], [[-10, -10, 60, 60], [350, 250, 500, 500]], [[5, 5, 0, 9]]];

function make(r) {
    const pick = list => list[Math.floor(r() * list.length)];
    const value = top => {
        const v = r() * top;
        return pick([String(Math.round(v)), String(Math.round(v)), v.toFixed(1), v.toFixed(3), "0"]);
    };
    const num = (neg, top) => {
        const pct = r() < 0.4;
        return (neg && r() < 0.3 ? "-" : "") + (pct ? value(100) + "%" : value(top));
    };
    const box = () => [num(true, 250), num(true, 250), num(true, 200), num(true, 200)].join(",");
    const poly = () => {
        const n = 3 + Math.floor(r() * 9), cx = 20 + r() * 60, cy = 20 + r() * 60, far = 5 + r() * 40;
        if (r() < 0.3)
            return Array.from({ length: n }, () => num(true, 400) + " " + num(true, 300)).join(",");
        return Array.from({ length: n }, (_, i) => {
            const a = Math.PI * 2 * i / n * (r() < 0.5 ? 1 : 1.02), d = far * (0.5 + r() / 2);
            return (Math.max(0, cx + d * Math.cos(a))).toFixed(2) + "% " + (Math.max(0, cy + d * Math.sin(a))).toFixed(2) + "%";
        }).join(",");
    };
    const part = () => pick([
        () => "rect", () => "ellipse", () => "input", () => "ellipse:" + box(), () => "poly:" + poly(), () => "poly:" + poly(),
        () => "cross:" + num(false, 200) + "," + num(false, 200), () => "hole:" + box(),
        () => "rects:" + Array.from({ length: 1 + Math.floor(r() * 6) }, box).join(";"),
        () => "rects:" + Array.from({ length: 1 + Math.floor(r() * 6) }, box).join(";")
    ])();
    let s = Array.from({ length: r() < 0.6 ? 1 : 1 + Math.floor(r() * 4) }, part).join(" | ");
    if (r() < 0.7)
        s += " " + pick(["cut", "round"]) + ":" + value(pick([5, 40, 200])) + (r() < 0.5 ? "/" + value(pick([5, 40, 200])) : "");
    if (r() < 0.1)
        s += pick([" nodraw", " debug"]);
    if (r() < 0.12) {
        // a slip of the finger
        const at = Math.floor(r() * s.length);
        s = s.substring(0, at) + pick(["", "", "-", "%", " ", ",", ";", ":", "|", "e", ".", "9"]) + s.substring(at + (r() < 0.5 ? 1 : 0));
    }
    return s;
}

// [{spec, w, h, flatness, region}]
export function cases(count) {
    const out = [];
    for (const spec of WRITTEN)
        for (const [w, h] of SIZES)
            for (const flatness of [0.25, 0.25 / 1.6])
                for (const region of spec.includes("input") ? REGIONS : [null])
                    out.push({ spec: spec, w: w, h: h, flatness: flatness, region: region });
    const r = random(20261226);
    for (let i = 0; i < count; ++i)
        out.push({
            spec: make(r), w: r() < 0.8 ? 20 + Math.floor(r() * 900) : 20 + r() * 900, h: r() < 0.8 ? 20 + Math.floor(r() * 700) : 20 + r() * 700,
            flatness: [0.25, 0.125, 0.25 / 1.6, 2][Math.floor(r() * 4)], region: REGIONS[Math.floor(r() * REGIONS.length)]
        });
    return out;
}

// the line outlines.cpp reads
export function line(c) {
    const esc = c.spec.replace(/\\/g, "\\\\").replace(/\n/g, "\\n").replace(/\r/g, "\\r").replace(/\t/g, "\\t");
    return [c.w, c.h, c.flatness, c.region ? c.region.map(b => b.join(",")).join(";") : "-", esc].join("\t");
}

// what outlines.cpp prints for a case, made by the editor's own code
export function mine(S, c) {
    const p = S.parse(c.spec);
    if (p.error)
        return { parse: p.error };
    const region = c.region ? c.region.map(b => ({ x: b[0], y: b[1], w: b[2], h: b[3] })) : null;
    const r = S.resolve(p.spec, c.w, c.h, region, c.flatness);
    return {
        parse: "", error: r.error, none: r.none, pending: r.pending, nodraw: p.spec.nodraw, debug: p.spec.debug,
        contours: r.contours.map(v => v.reduce((a, q) => (a.push(q.x, q.y), a), []))
    };
}

// "" when the two agree: the same words and flags, the same points in the
// same order to within 1e-6 px (the engines' sin and cos end in other digits)
export function differ(a, b) {
    for (const k of ["parse", "error", "none", "pending", "nodraw", "debug"])
        if (a[k] !== b[k])
            return k + ": " + JSON.stringify(a[k]) + " against " + JSON.stringify(b[k]);
    if (a.parse)
        return "";
    if (a.contours.length !== b.contours.length)
        return a.contours.length + " contours against " + b.contours.length;
    for (let i = 0; i < a.contours.length; ++i) {
        const u = a.contours[i], v = b.contours[i];
        if (u.length !== v.length)
            return "contour " + i + ": " + u.length / 2 + " points against " + v.length / 2;
        for (let k = 0; k < u.length; ++k)
            if (!(Math.abs(u[k] - v[k]) <= 1e-6))
                return "contour " + i + " point " + (k >> 1) + ": " + u[k] + " against " + v[k];
    }
    return "";
}

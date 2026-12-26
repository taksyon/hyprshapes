// editor/js/spec.mjs
// The shape language and its geometry in JavaScript: a line by line twin of
// src/shape/ShapeSpec.cpp and src/shape/ShapeGeom.cpp, for the editor. Keep
// the two alike: tests/editor/compare.mjs runs both over the same specs and
// sizes and fails on any difference, error texts included.

export const MAX_SPEC_LENGTH = 4096;
export const MAX_PARTS = 16;
export const MAX_RECTS = 32;
export const MAX_CONTOURS = 8;
export const MAX_SEGMENTS = 512;
export const MAX_POINTS = 64;
export const FLATNESS = 0.25;
const ELLIPSE_MIN_SEGS = 16;
const ELLIPSE_MAX_SEGS = 256;
const CORNER_MAX_STEPS = 64;

// ---- text ----------------------------------------------------------------

function space(c) {
    return c === " " || c === "\t" || c === "\n" || c === "\r";
}

function trim(s) {
    let a = 0, b = s.length;
    while (a < b && space(s[a])) ++a;
    while (b > a && space(s[b - 1])) --b;
    return s.substring(a, b);
}

function split(s, sep) {
    return s.split(sep).map(trim);
}

// the length in bytes of UTF-8, which is what the plugin counts
function byteLength(s) {
    let n = 0;
    for (const ch of s) {
        const c = ch.codePointAt(0);
        n += c < 0x80 ? 1 : c < 0x800 ? 2 : c < 0x10000 ? 3 : 4;
    }
    return n;
}

// a plain non-negative decimal, as std::from_chars reads it; NaN when not one
const NUMBER = /^(\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?$/;
export function parseNumber(s) {
    const m = NUMBER.exec(s);
    if (!m)
        return NaN;
    const v = Number(s);
    // from_chars calls a number too small for a double out of range
    if (!isFinite(v) || v > 1e6 || (v === 0 && /[1-9]/.test(m[1])))
        return NaN;
    return v;
}

// "12", "50%", "-8": {v, pct, fromEnd}, or null
export function parseNum(text) {
    let s = trim(text);
    const n = { v: 0, pct: false, fromEnd: false };
    if (s[0] === "-") {
        n.fromEnd = true;
        s = s.substring(1);
    }
    if (s !== "" && s[s.length - 1] === "%") {
        n.pct = true;
        s = s.substring(0, s.length - 1);
    }
    n.v = parseNumber(s);
    return isNaN(n.v) ? null : n;
}

// what a spec is refused with, thrown and caught inside parse()
function refusal(why) {
    return { refusal: why };
}

function num(s) {
    const n = parseNum(s);
    if (!n)
        throw refusal("not a number: \"" + trim(s) + "\"");
    return n;
}

function box(s) {
    const f = split(s, ",");
    if (f.length !== 4)
        throw refusal("a box is x,y,w,h: \"" + s + "\"");
    return f.map(num);
}

function corner(arg, spec, kind) {
    if (spec.mods)
        throw refusal("only one of cut: and round:");
    const slash = arg.indexOf("/");
    const a = parseNumber(slash < 0 ? arg : arg.substring(0, slash));
    const b = slash < 0 ? 0 : parseNumber(arg.substring(slash + 1));
    if (isNaN(a) || isNaN(b))
        throw refusal("cut: and round: take N or N/M (px): \"" + arg + "\"");
    spec.mods = { kind: kind, convex: a, concave: b };
}

// the trailing mods of one part taken off: [what is left, were there any]
function peelMods(part, spec) {
    let any = false;
    for (;;) {
        part = trim(part);
        const sp = Math.max(part.lastIndexOf(" "), part.lastIndexOf("\t"));
        const tok = sp < 0 ? part : part.substring(sp + 1);
        if (tok === "nodraw")
            spec.nodraw = true;
        else if (tok === "debug")
            spec.debug = true;
        else if (tok.startsWith("cut:"))
            corner(tok.substring(4), spec, "cut");
        else if (tok.startsWith("round:"))
            corner(tok.substring(6), spec, "round");
        else
            return [part, any];
        any = true;
        part = sp < 0 ? "" : part.substring(0, sp);
    }
}

function parsePart(p) {
    if (p === "input" || p === "rect" || p === "ellipse")
        return { type: p, nums: [] };
    if (p.startsWith("rects:")) {
        const nums = [];
        for (const b of split(p.substring(6), ";"))
            nums.push(...box(b));
        if (nums.length / 4 > MAX_RECTS)
            throw refusal("more than " + MAX_RECTS + " rects");
        return { type: "rects", nums: nums };
    }
    if (p.startsWith("hole:"))
        return { type: "hole", nums: box(p.substring(5)) };
    if (p.startsWith("ellipse:"))
        return { type: "ellipse", nums: box(p.substring(8)) };
    if (p.startsWith("poly:")) {
        const pts = split(p.substring(5), ",");
        if (pts.length < 3 || pts.length > MAX_POINTS)
            throw refusal("poly: takes 3 to " + MAX_POINTS + " points");
        const nums = [];
        for (const pt of pts) {
            const sp = pt.search(/[ \t]/);
            if (sp < 0)
                throw refusal("a poly: point is \"x y\": \"" + pt + "\"");
            nums.push(num(pt.substring(0, sp)), num(pt.substring(sp + 1)));
        }
        return { type: "poly", nums: nums };
    }
    if (p.startsWith("cross:")) {
        const f = split(p.substring(6), ",");
        if (f.length !== 2)
            throw refusal("cross: takes W,H");
        const nums = [];
        for (const x of f) {
            const n = num(x);
            if (n.fromEnd)
                throw refusal("cross: sizes cannot be negative");
            nums.push(n);
        }
        return { type: "cross", nums: nums };
    }
    throw refusal("unknown part: \"" + p + "\"");
}

// {spec, error}: error "" when it parsed. A spec is
//   {parts: [{type, nums: [{v, pct, fromEnd}]}], off, mods: null or
//    {kind: "cut"|"round", convex, concave}, nodraw, debug}
export function parse(text) {
    const spec = { parts: [], off: false, mods: null, nodraw: false, debug: false };
    try {
        text = trim(text);
        if (text === "")
            throw refusal("empty spec");
        if (byteLength(text) > MAX_SPEC_LENGTH)
            throw refusal("spec longer than " + MAX_SPEC_LENGTH + " characters");
        const parts = split(text, "|");
        if (parts.length > MAX_PARTS)
            throw refusal("more than " + MAX_PARTS + " parts");
        for (let i = 0; i < parts.length; ++i) {
            const [p, any] = peelMods(parts[i], spec);
            if (any && i + 1 !== parts.length)
                throw refusal("cut:, round:, nodraw and debug go at the end");
            if (p === "")
                throw refusal("an empty part");
            if (p === "off")
                spec.off = true;
            else
                spec.parts.push(parsePart(p));
        }
        if (spec.off && (spec.parts.length || spec.mods || spec.nodraw || spec.debug))
            throw refusal("off stands alone");
        if (!spec.off && spec.parts.every(p => p.type === "hole"))
            throw refusal("only holes: nothing to cut them from");
    } catch (e) {
        if (e.refusal === undefined)
            throw e;
        return { spec: spec, error: e.refusal };
    }
    return { spec: spec, error: "" };
}

export function formatNum(n) {
    return (n.fromEnd ? "-" : "") + String(n.v) + (n.pct ? "%" : "");
}

function formatPart(p) {
    const s = p.nums.map(formatNum);
    const groups = (size, inner, outer) => {
        const out = [];
        for (let i = 0; i < s.length; i += size)
            out.push(s.slice(i, i + size).join(inner));
        return out.join(outer);
    };
    if (p.nums.length === 0)
        return p.type;
    if (p.type === "poly")
        return "poly:" + groups(2, " ", ",");
    return p.type + ":" + groups(4, ",", ";");
}

// the text of a spec; parse(format(spec)) is the same spec
export function format(spec) {
    if (spec.off)
        return "off";
    let s = spec.parts.map(formatPart).join(" | ");
    if (spec.mods)
        s += " " + spec.mods.kind + ":" + spec.mods.convex + (spec.mods.concave > 0 ? "/" + spec.mods.concave : "");
    if (spec.nodraw)
        s += " nodraw";
    if (spec.debug)
        s += " debug";
    return s;
}

// ---- geometry (ShapeGeom.cpp) ---------------------------------------------

// std::round: halves away from zero
function cround(x) {
    const t = Math.trunc(x);
    return Math.abs(x - t) >= 0.5 ? t + Math.sign(x) : t;
}

function clamp(x, lo, hi) {
    return x < lo ? lo : x > hi ? hi : x;
}

function near(a, b) {
    return Math.abs(a.x - b.x) < 1e-9 && Math.abs(a.y - b.y) < 1e-9;
}

function dropDuplicates(v) {
    const out = [];
    for (const p of v)
        if (!out.length || !near(out[out.length - 1], p))
            out.push(p);
    while (out.length > 1 && near(out[0], out[out.length - 1]))
        out.pop();
    return out;
}

function dropCollinear(v) {
    let changed = true;
    while (changed && v.length >= 3) {
        changed = false;
        for (let i = 0; i < v.length && v.length >= 3; ++i) {
            const a = v[(i + v.length - 1) % v.length], b = v[i], c = v[(i + 1) % v.length];
            const ix = b.x - a.x, iy = b.y - a.y, ox = c.x - b.x, oy = c.y - b.y;
            if (Math.abs(ix * oy - iy * ox) < 1e-9 && ix * ox + iy * oy > 0) {
                v.splice(i, 1);
                changed = true;
                --i;
            }
        }
    }
    return v;
}

export function area(c) {
    let s = 0;
    for (let i = 0; i < c.length; ++i) {
        const a = c[i], b = c[(i + 1) % c.length];
        s += a.x * b.y - b.x * a.y;
    }
    return s / 2;
}

function rectsToContours(rectsIn, holesIn) {
    let rects = rectsIn.filter(r => r.w > 0 && r.h > 0);
    let holes = holesIn.filter(r => r.w > 0 && r.h > 0);
    if (!rects.length)
        return [];
    if (rects.length > MAX_RECTS) {
        const x0 = Math.min(...rects.map(r => r.x)), y0 = Math.min(...rects.map(r => r.y));
        const x1 = Math.max(...rects.map(r => r.x + r.w)), y1 = Math.max(...rects.map(r => r.y + r.h));
        rects = [{ x: x0, y: y0, w: x1 - x0, h: y1 - y0 }];
        holes = [];
    }
    holes = holes.slice(0, MAX_RECTS);

    const sorted = list => [...new Set(list)].sort((a, b) => a - b);
    const all = rects.concat(holes);
    const xs = sorted(all.map(r => r.x).concat(all.map(r => r.x + r.w)));
    const ys = sorted(all.map(r => r.y).concat(all.map(r => r.y + r.h)));
    const nx = xs.length - 1, ny = ys.length - 1;
    if (nx < 1 || ny < 1)
        return [];

    const covers = (r, i, j) => r.x <= xs[i] && xs[i + 1] <= r.x + r.w && r.y <= ys[j] && ys[j + 1] <= r.y + r.h;
    const fill = [];
    for (let j = 0; j < ny; ++j)
        for (let i = 0; i < nx; ++i)
            fill.push(rects.some(r => covers(r, i, j)) && !holes.some(r => covers(r, i, j)));
    const filled = (i, j) => i >= 0 && j >= 0 && i < nx && j < ny && fill[j * nx + i];

    // boundary edges between grid points, filled side on the right
    const stride = nx + 1;
    const vid = (i, j) => j * stride + i;
    const edges = [];
    const edge = (from, to, dx, dy) => edges.push({ from: from, to: to, dx: dx, dy: dy, used: false });
    for (let j = 0; j < ny; ++j)
        for (let i = 0; i < nx; ++i) {
            if (!filled(i, j))
                continue;
            if (!filled(i, j - 1))
                edge(vid(i, j), vid(i + 1, j), 1, 0);
            if (!filled(i + 1, j))
                edge(vid(i + 1, j), vid(i + 1, j + 1), 0, 1);
            if (!filled(i, j + 1))
                edge(vid(i + 1, j + 1), vid(i, j + 1), -1, 0);
            if (!filled(i - 1, j))
                edge(vid(i, j + 1), vid(i, j), 0, -1);
        }
    const out = [];
    for (let k = 0; k < stride * (ny + 1); ++k)
        out.push([]);
    for (const e of edges)
        out[e.from].push(e);

    const result = [];
    for (const first of edges) {
        if (first.used)
            continue;
        let c = [];
        let e = first;
        while (e && !e.used) {
            e.used = true;
            c.push({ x: xs[e.from % stride], y: ys[Math.floor(e.from / stride)] });
            // rects touching at a corner: turn right, each piece its own contour
            let next = null, score = -1;
            for (const n of out[e.to]) {
                if (n.used)
                    continue;
                const cr = e.dx * n.dy - e.dy * n.dx;
                const s = cr > 0 ? 2 : (e.dx * n.dx + e.dy * n.dy > 0 ? 1 : 0);
                if (s > score) {
                    score = s;
                    next = n;
                }
            }
            e = next;
        }
        c = dropCollinear(dropDuplicates(c));
        if (c.length >= 3)
            result.push(c);
    }
    return result;
}

function polygonContour(pts) {
    if (!pts.every(p => isFinite(p.x) && isFinite(p.y)))
        return null;
    const v = dropDuplicates(pts);
    if (v.length < 3)
        return null;
    const a = area(v);
    if (Math.abs(a) < 1e-6)
        return null;
    if (a < 0)
        v.reverse();
    return v;
}

function flatStep(r, flatness) {
    if (!(flatness > 0) || !isFinite(flatness))
        flatness = FLATNESS;
    if (!(r > flatness))
        return Math.PI;
    return 2 * Math.acos(1 - flatness / r);
}

function ellipseSegments(rx, ry, flatness) {
    const r = Math.max(rx, ry);
    if (!(r > 0) || !isFinite(r))
        return ELLIPSE_MIN_SEGS;
    const n = Math.ceil(2 * Math.PI / flatStep(r, flatness));
    return clamp(Math.ceil(n / 4), ELLIPSE_MIN_SEGS / 4, ELLIPSE_MAX_SEGS / 4) * 4;
}

export function arcSteps(r, angle, flatness) {
    if (!(r > 0) || !isFinite(r) || !isFinite(angle))
        return 2;
    return clamp(Math.ceil(Math.abs(angle) / flatStep(r, flatness)), 2, CORNER_MAX_STEPS);
}

function ellipseContour(b, flatness) {
    if (!(b.w > 0 && b.h > 0) || !isFinite(b.x + b.y + b.w + b.h))
        return null;
    const v = [];
    const cx = b.x + b.w / 2, cy = b.y + b.h / 2;
    const n = ellipseSegments(b.w / 2, b.h / 2, flatness);
    for (let k = 0; k < n; ++k) {
        if (k % (n / 4) === 0) {
            const q = k / (n / 4);
            v.push({ x: cx + (q === 0 ? b.w / 2 : q === 2 ? -b.w / 2 : 0), y: cy + (q === 1 ? b.h / 2 : q === 3 ? -b.h / 2 : 0) });
            continue;
        }
        const t = 2 * Math.PI * k / n;
        v.push({ x: cx + b.w / 2 * Math.cos(t), y: cy + b.h / 2 * Math.sin(t) });
    }
    return v;
}

// every corner of one contour cut or rounded
function applyCorners(c, mods, flatness) {
    const SPIKE = 170 * Math.PI / 180;
    const n = c.length;
    if (n < 3 || (!(mods.convex > 0) && !(mods.concave > 0)))
        return c;
    const out = [];
    for (let i = 0; i < n; ++i) {
        const p = c[(i + n - 1) % n], v = c[i], q = c[(i + 1) % n];
        const lin = Math.hypot(v.x - p.x, v.y - p.y), lout = Math.hypot(q.x - v.x, q.y - v.y);
        if (lin < 1e-9 || lout < 1e-9) {
            out.push(v);
            continue;
        }
        const ix = (v.x - p.x) * (1 / lin), iy = (v.y - p.y) * (1 / lin);
        const ox = (q.x - v.x) * (1 / lout), oy = (q.y - v.y) * (1 / lout);
        const cr = ix * oy - iy * ox, dt = ix * ox + iy * oy;
        if (Math.abs(cr) < 1e-6 && dt > 0) {
            out.push(v);
            continue;
        }
        const amount = cr > 0 ? mods.convex : mods.concave;
        const limit = Math.min(lin, lout) / 2;
        if (!(amount > 1e-9)) {
            out.push(v);
            continue;
        }
        const across = t => {
            out.push({ x: v.x - ix * t, y: v.y - iy * t }, { x: v.x + ox * t, y: v.y + oy * t });
        };
        if (mods.kind === "cut") {
            across(Math.min(amount, limit));
            continue;
        }
        const alpha = Math.atan2(cr, dt); // the turn, positive right
        if (Math.abs(alpha) > SPIKE) {
            across(Math.min(amount * Math.tan(SPIKE / 2), limit));
            continue;
        }
        const tanh = Math.abs(cr) / (1 + dt);
        const t = Math.min(amount * tanh, limit);
        const rho = t / tanh;
        if (!(t > 1e-9) || !(rho > 1e-9)) {
            out.push(v);
            continue;
        }
        const p1 = { x: v.x - ix * t, y: v.y - iy * t }, p2 = { x: v.x + ox * t, y: v.y + oy * t };
        const nx = cr > 0 ? -iy : iy, ny = cr > 0 ? ix : -ix;
        const mx = p1.x + nx * rho, my = p1.y + ny * rho;
        const a0 = Math.atan2(p1.y - my, p1.x - mx);
        const steps = arcSteps(rho, alpha, flatness);
        for (let k = 0; k <= steps; ++k) {
            const a = a0 + alpha * k / steps;
            out.push(k === 0 ? p1 : k === steps ? p2 : { x: mx + rho * Math.cos(a), y: my + rho * Math.sin(a) });
        }
    }
    return dropDuplicates(out);
}

export function boundsOf(contours) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const c of contours)
        for (const p of c) {
            x0 = Math.min(x0, p.x);
            x1 = Math.max(x1, p.x);
            y0 = Math.min(y0, p.y);
            y1 = Math.max(y1, p.y);
        }
    return x0 > x1 ? { x: 0, y: 0, w: 0, h: 0 } : { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
}

function segmentsOf(contours) {
    return contours.reduce((n, c) => n + c.length, 0);
}

function validate(contours) {
    if (contours.length > MAX_CONTOURS)
        return "too many outlines (" + contours.length + ", at most " + MAX_CONTOURS + ")";
    if (segmentsOf(contours) > MAX_SEGMENTS)
        return "too many segments (" + segmentsOf(contours) + ", at most " + MAX_SEGMENTS + ")";
    for (const c of contours) {
        if (c.length < 3)
            return "an outline with fewer than 3 points";
        if (!c.every(p => isFinite(p.x) && isFinite(p.y)))
            return "a coordinate that is not a number";
        if (Math.abs(area(c)) < 1e-6)
            return "an outline with no area";
    }
    return "";
}

// even-odd over every contour, as the plugin's hit test
export function contains(contours, x, y) {
    let inside = false;
    for (const c of contours)
        for (let i = 0, j = c.length - 1; i < c.length; j = i++) {
            const a = c[i], b = c[j];
            if ((a.y > y) !== (b.y > y) && x < a.x + (y - a.y) * (b.x - a.x) / (b.y - a.y))
                inside = !inside;
        }
    return inside;
}

// ---- resolving (ShapeSpec.cpp) ---------------------------------------------

// where a position lies along `total` px
export function coord(n, total) {
    const v = n.pct ? n.v * total / 100 : n.v;
    return n.fromEnd ? total - v : v;
}

export function sizeOf(n, total) {
    return n.pct ? n.v * total / 100 : n.v;
}

// four nums from `at` on, as a box in px
export function resolveBox(nums, at, w, h) {
    const x = coord(nums[at], w), y = coord(nums[at + 1], h);
    const bw = sizeOf(nums[at + 2], w), bh = sizeOf(nums[at + 3], h);
    return { x: x, y: y, w: nums[at + 2].fromEnd ? w - bw - x : bw, h: nums[at + 3].fromEnd ? h - bh - y : bh };
}

export function crossBoxes(nums, w, h) {
    const vw = sizeOf(nums[0], w), hh = sizeOf(nums[1], h);
    return [{ x: (w - vw) / 2, y: 0, w: vw, h: h }, { x: 0, y: (h - hh) / 2, w: w, h: hh }];
}

// to whole px, cut to the window
function snap(b, w, h) {
    const x0 = clamp(cround(b.x), 0, Math.ceil(w)), y0 = clamp(cround(b.y), 0, Math.ceil(h));
    const x1 = clamp(cround(b.x + b.w), 0, Math.ceil(w)), y1 = clamp(cround(b.y + b.h), 0, Math.ceil(h));
    return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
}

function overlaps(a, b) {
    return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
}

function insideBox(a, b) {
    return a.x >= b.x && a.y >= b.y && a.x + a.w <= b.x + b.w && a.y + a.h <= b.y + b.h;
}

export function usesInput(spec) {
    return spec.parts.some(p => p.type === "input");
}

function resolveAt(spec, w, h, region, flatness) {
    const r = { contours: [], sharp: [], bounds: null, segments: 0, none: true, error: "", pending: false };
    const fail = why => {
        r.error = why;
        return r;
    };
    if (spec.off)
        return r;
    if (!(w > 0 && h > 0) || !isFinite(w) || !isFinite(h))
        return fail("the window has no size");
    if (usesInput(spec) && !region) {
        r.pending = true;
        return fail("input: the window sets no input region");
    }

    const WINDOW = { x: 0, y: 0, w: w, h: h };
    const rects = [], holes = [], rectBoxes = [], holeBoxes = [], curves = [];
    const addRect = b => {
        rects.push(snap(b, w, h));
        rectBoxes.push(b);
    };
    for (const p of spec.parts) {
        switch (p.type) {
        case "input":
            for (const x of region) {
                const x0 = Math.max(x.x, 0), y0 = Math.max(x.y, 0);
                const x1 = Math.min(x.x + x.w, Math.ceil(w)), y1 = Math.min(x.y + x.h, Math.ceil(h));
                if (x1 > x0 && y1 > y0) {
                    const b = { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
                    rects.push(b);
                    rectBoxes.push(b);
                }
            }
            break;
        case "rect":
            addRect(WINDOW);
            break;
        case "rects":
            for (let i = 0; i + 3 < p.nums.length; i += 4)
                addRect(resolveBox(p.nums, i, w, h));
            break;
        case "hole": {
            const b = resolveBox(p.nums, 0, w, h);
            holes.push(snap(b, w, h));
            holeBoxes.push(b);
            break;
        }
        case "cross":
            crossBoxes(p.nums, w, h).forEach(addRect);
            break;
        case "ellipse": {
            const c = ellipseContour(p.nums.length ? resolveBox(p.nums, 0, w, h) : WINDOW, flatness);
            if (!c)
                return fail("ellipse: an empty box");
            curves.push(c);
            break;
        }
        case "poly": {
            const pts = [];
            for (let i = 0; i + 1 < p.nums.length; i += 2)
                pts.push({ x: coord(p.nums[i], w), y: coord(p.nums[i + 1], h) });
            const c = polygonContour(pts);
            if (!c)
                return fail("poly: no area");
            curves.push(c);
            break;
        }
        }
    }

    const curveBoxes = curves.map(c => boundsOf([c]));
    if (!curveBoxes.every(b => overlaps(b, WINDOW)))
        return fail("poly: or ellipse outside the window");
    for (let i = 0; i < curveBoxes.length; ++i) {
        for (let j = i + 1; j < curveBoxes.length; ++j)
            if (overlaps(curveBoxes[i], curveBoxes[j]))
                return fail("poly: and ellipse parts may not overlap each other");
        if (rectBoxes.some(b => overlaps(curveBoxes[i], b)))
            return fail("poly: and ellipse parts may not overlap rect parts");
        if (rects.length && holeBoxes.some(b => overlaps(curveBoxes[i], b)))
            return fail("hole: only cuts rect parts when there are any");
    }

    let contours = rectsToContours(rects, holes);
    if (!rects.length)
        for (let i = 0; i < holeBoxes.length; ++i) {
            if (!curveBoxes.some(c => insideBox(holeBoxes[i], c)))
                return fail("hole: outside every part");
            const b = holes[i];
            if (b.w > 0 && b.h > 0)
                contours.push([{ x: b.x, y: b.y }, { x: b.x, y: b.y + b.h }, { x: b.x + b.w, y: b.y + b.h }, { x: b.x + b.w, y: b.y }]);
        }
    contours = contours.concat(curves);
    r.sharp = contours; // before cuts and rounding, for the editor's handles

    if (spec.mods)
        contours = contours.map(c => applyCorners(c, spec.mods, flatness));
    r.segments = segmentsOf(contours);
    if (!contours.length)
        return fail("the shape is empty");
    const bad = validate(contours);
    if (bad)
        return fail(bad);
    r.contours = contours;
    r.bounds = boundsOf(contours);
    r.none = false;
    return r;
}

// Resolves a parsed spec against a window of w x h logical px. `region`: the
// window's input region as [{x, y, w, h}] in whole px, null when it sets
// none. Gives {contours: [[{x, y}]], none, error, pending, segments, bounds}
// and `sharp`, the contours before cuts and rounding.
export function resolve(spec, w, h, region, flatness) {
    if (!(flatness > 0) || !isFinite(flatness))
        flatness = FLATNESS;
    let r;
    for (let attempt = 0; attempt < 24; ++attempt, flatness *= 2) {
        r = resolveAt(spec, w, h, region || null, flatness);
        if (r.segments <= MAX_SEGMENTS)
            break;
    }
    return r;
}

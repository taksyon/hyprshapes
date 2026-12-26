// editor/js/model.mjs
// What the editor does to a spec (spec.mjs), free of any QML: handles and
// what dragging one changes, snapping, anchors, points and parts added,
// removed and turned into one another, the Lua text of a rule. Every
// function that edits returns a new spec. tests/editor/model_test.mjs runs it.
import * as S from "./spec.mjs";

export function clone(spec) {
    return JSON.parse(JSON.stringify(spec));
}

// digits that dragging leaves behind (0.30000000000000004) taken off
function tidy(v, digits) {
    return Number(v.toFixed(digits));
}

function limit(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v));
}

// ---- numbers and their anchors ---------------------------------------------

// what the number `i` of a part is: its axis, and position or size
export function role(type, i) {
    if (type === "poly")
        return { axis: i % 2 ? "y" : "x", size: false };
    if (type === "cross")
        return { axis: i ? "y" : "x", size: true };
    return { axis: i % 2 ? "y" : "x", size: i % 4 > 1 };
}

// a number written as `like` is (px or %, from which edge) that lies `px`
// from the left or top of `total`
export function numAt(like, px, total, digits) {
    const v = Math.max(0, like.fromEnd ? total - px : px);
    return like.pct
        ? { v: tidy(total > 0 ? v / total * 100 : 0, digits === undefined ? 2 : digits), pct: true, fromEnd: like.fromEnd }
        : { v: tidy(v, digits === undefined ? 0 : digits), pct: false, fromEnd: like.fromEnd };
}

// where number `i` of `part` lies: a position from the left or top, a size
// in px (a "-" size as wide as it comes out)
function pxOf(part, i, w, h) {
    const r = role(part.type, i);
    const total = r.axis === "x" ? w : h;
    const n = part.nums[i];
    if (!r.size || part.type === "cross")
        return r.size ? S.sizeOf(n, total) : S.coord(n, total);
    return n.fromEnd ? total - S.sizeOf(n, total) - S.coord(part.nums[i - 2], total) : S.sizeOf(n, total);
}

// number `i` written another way, meaning the same at this size
export function reanchor(spec, partIndex, i, how, w, h) {
    const out = clone(spec);
    const part = out.parts[partIndex];
    const r = role(part.type, i);
    const total = r.axis === "x" ? w : h;
    const n = part.nums[i];
    const like = {
        pct: how.pct === undefined ? n.pct : how.pct,
        fromEnd: part.type === "cross" ? false : how.fromEnd === undefined ? n.fromEnd : how.fromEnd
    };
    let px = pxOf(part, i, w, h);
    if (r.size && like.fromEnd)
        px += S.coord(part.nums[i - 2], total);
    part.nums[i] = numAt(like, px, total, 2);
    return out;
}

export function setValue(spec, partIndex, i, v) {
    const out = clone(spec);
    out.parts[partIndex].nums[i].v = limit(v, 0, 1e6);
    return out;
}

// ---- boxes, points, what is under the pointer --------------------------------

// the boxes of a part in px, in the order of its numbers
export function boxesOf(part, w, h) {
    if (part.type === "cross")
        return S.crossBoxes(part.nums, w, h);
    if (part.type === "poly" || part.type === "input")
        return [];
    if (!part.nums.length)
        return [{ x: 0, y: 0, w: w, h: h }];
    const out = [];
    for (let i = 0; i + 3 < part.nums.length; i += 4)
        out.push(S.resolveBox(part.nums, i, w, h));
    return out;
}

export function pointsOf(part, w, h) {
    const out = [];
    if (part.type === "poly")
        for (let i = 0; i + 1 < part.nums.length; i += 2)
            out.push({ x: S.coord(part.nums[i], w), y: S.coord(part.nums[i + 1], h) });
    return out;
}

// {part, item} at a point: the last part drawn there, holes first; null
export function hit(spec, x, y, w, h) {
    const inBox = b => x >= b.x && x < b.x + b.w && y >= b.y && y < b.y + b.h;
    const order = spec.parts.map((p, i) => i).reverse();
    order.sort((a, b) => (spec.parts[b].type === "hole") - (spec.parts[a].type === "hole"));
    for (const i of order) {
        const p = spec.parts[i];
        if (p.type === "poly") {
            if (S.contains([pointsOf(p, w, h)], x, y))
                return { part: i, item: -1 };
            continue;
        }
        const boxes = boxesOf(p, w, h);
        for (let k = boxes.length - 1; k >= 0; --k) {
            const b = boxes[k];
            if (!inBox(b))
                continue;
            if (p.type === "ellipse" && Math.pow((x - b.x - b.w / 2) / (b.w / 2), 2) + Math.pow((y - b.y - b.h / 2) / (b.h / 2), 2) > 1)
                continue;
            return { part: i, item: p.type === "rects" ? k : -1 };
        }
    }
    return null;
}

// ---- snapping ----------------------------------------------------------------

// the lines a drag may stick to: the window's edges and middle, and every
// edge and point of the shape but the item being dragged
export function snapLines(spec, skip, w, h) {
    const xs = [0, w / 2, w], ys = [0, h / 2, h];
    spec.parts.forEach((p, i) => {
        const mine = skip && skip.part === i;
        if (p.type === "poly")
            pointsOf(p, w, h).forEach((q, k) => {
                if (!mine || (skip.item >= 0 && skip.item !== k)) {
                    xs.push(q.x);
                    ys.push(q.y);
                }
            });
        else if (p.nums.length)
            boxesOf(p, w, h).forEach((b, k) => {
                if (!mine || (skip.item >= 0 && skip.item !== k)) {
                    xs.push(b.x, b.x + b.w);
                    ys.push(b.y, b.y + b.h);
                }
            });
    });
    return { x: xs, y: ys };
}

function nearest(px, lines, reach) {
    let best = null;
    for (const l of lines || [])
        if (Math.abs(l - px) <= reach && (best === null || Math.abs(l - px) < Math.abs(best - px)))
            best = l;
    return best;
}

// opts: {lines: {x, y} or null, reach: px a line pulls from, grid: px or 0}.
// A % number goes by whole per cent when there is a grid.
function snapped(like, px, total, axis, opts, guides) {
    const line = nearest(px, opts.lines && opts.lines[axis], opts.reach || 0);
    if (line !== null) {
        guides.push({ axis: axis, at: line });
        return numAt(like, line, total, line === Math.round(line) || like.pct ? undefined : 2);
    }
    const n = numAt(like, px, total);
    if (opts.grid > 0) {
        const step = like.pct ? 1 : opts.grid;
        n.v = tidy(Math.round((like.fromEnd ? total - px : px) / (like.pct ? total / 100 : 1) / step) * step, 4);
        if (n.v < 0)
            n.v = 0;
    }
    return n;
}

// ---- handles ------------------------------------------------------------------

const EDGES = { nw: "lt", n: "t", ne: "rt", e: "r", se: "rb", s: "b", sw: "lb", w: "l" };

// one corner the cut or the rounding can be dragged at, of the convex or the
// concave ones: the top left most that is a real corner
function modCorner(sharp, convex) {
    let best = null;
    for (const c of sharp)
        for (let i = 0; i < c.length; ++i) {
            const p = c[(i + c.length - 1) % c.length], v = c[i], q = c[(i + 1) % c.length];
            const lin = Math.hypot(v.x - p.x, v.y - p.y), lout = Math.hypot(q.x - v.x, q.y - v.y);
            if (lin < 1 || lout < 1)
                continue;
            const ix = (v.x - p.x) / lin, iy = (v.y - p.y) / lin, ox = (q.x - v.x) / lout, oy = (q.y - v.y) / lout;
            const cr = ix * oy - iy * ox, dt = ix * ox + iy * oy;
            if ((cr > 0) !== convex || Math.abs(cr) < 0.17)
                continue;
            if (best && best.v.x + best.v.y <= v.x + v.y)
                continue;
            const bl = Math.hypot(ox - ix, oy - iy);
            best = {
                v: v, bx: (ox - ix) / bl, by: (oy - iy) / bl,
                tan: Math.abs(cr) / (1 + dt), limit: Math.min(lin, lout) / 2
            };
        }
    return best;
}

// The handles of a selection ({part, item}), each {kind, x, y, ...}:
//   point, mid        a poly's points, and the middles of its edges
//   box + which       eight round a box
//   cross + which     w: the upright's side, h: the bar's side
//   mod + which       convex, concave: how much is cut or rounded
// `gap`: how far from its corner a mod handle starts, in px.
export function handles(spec, sel, w, h, sharp, gap) {
    const out = [];
    const part = sel ? spec.parts[sel.part] : null;
    if (part && part.type === "poly") {
        const pts = pointsOf(part, w, h);
        pts.forEach((p, i) => {
            const q = pts[(i + 1) % pts.length];
            if (pts.length < S.MAX_POINTS)
                out.push({ kind: "mid", part: sel.part, item: i, x: (p.x + q.x) / 2, y: (p.y + q.y) / 2 });
        });
        pts.forEach((p, i) => out.push({ kind: "point", part: sel.part, item: i, x: p.x, y: p.y }));
    } else if (part && part.type === "cross") {
        const [v, b] = boxesOf(part, w, h);
        out.push({ kind: "cross", which: "w", part: sel.part, item: 0, x: v.x + v.w, y: b.y / 2 });
        out.push({ kind: "cross", which: "h", part: sel.part, item: 1, x: v.x / 2, y: b.y + b.h });
    } else if (part && part.nums.length) {
        const k = part.type === "rects" ? sel.item : 0;
        const b = boxesOf(part, w, h)[k];
        if (b)
            for (const which in EDGES) {
                const e = EDGES[which];
                out.push({
                    kind: "box", which: which, part: sel.part, item: k,
                    x: b.x + (e.includes("l") ? 0 : e.includes("r") ? b.w : b.w / 2),
                    y: b.y + (e.includes("t") ? 0 : e.includes("b") ? b.h : b.h / 2)
                });
            }
    }
    if (spec.mods && sharp)
        for (const which of ["convex", "concave"]) {
            const c = modCorner(sharp, which === "convex");
            if (!c)
                continue;
            const t = Math.min(spec.mods[which] * (spec.mods.kind === "round" ? c.tan : 1), c.limit);
            out.push({ kind: "mod", which: which, x: c.v.x + c.bx * (gap + t), y: c.v.y + c.by * (gap + t), corner: c, gap: gap });
        }
    return out;
}

// the spec with a handle dragged to x, y: {spec, guides}. `spec` and
// `handle` are those of when the drag began, so a drag never adds up.
export function drag(spec, handle, x, y, w, h, opts) {
    const out = clone(spec);
    const guides = [];
    x = limit(x, 0, w);
    y = limit(y, 0, h);
    if (handle.kind === "mod") {
        const c = handle.corner;
        const t = Math.max(0, (x - c.v.x) * c.bx + (y - c.v.y) * c.by - handle.gap);
        out.mods[handle.which] = Math.round(Math.min(t, c.limit) / (spec.mods.kind === "round" ? c.tan : 1));
        return { spec: out, guides: guides };
    }
    const nums = out.parts[handle.part].nums;
    if (handle.kind === "point") {
        const i = handle.item * 2;
        nums[i] = snapped(nums[i], x, w, "x", opts, guides);
        nums[i + 1] = snapped(nums[i + 1], y, h, "y", opts, guides);
    } else if (handle.kind === "cross") {
        const i = handle.item, total = i ? h : w;
        const size = Math.abs((i ? y : x) - total / 2) * 2;
        nums[i] = snapped(nums[i], size, total, i ? "y" : "x", { grid: opts.grid }, guides);
    } else if (handle.kind === "box") {
        const at = handle.item * 4, e = EDGES[handle.which];
        const b = S.resolveBox(nums, at, w, h);
        const axis = (lo, hi, px, i, from, to, total, name) => {
            if (!e.includes(lo) && !e.includes(hi))
                return;
            const size = nums[at + i + 2];
            if (e.includes(lo)) {
                nums[at + i] = snapped(nums[at + i], Math.min(px, to - 1), total, name, opts, guides);
                if (!size.fromEnd)
                    nums[at + i + 2] = numAt(size, Math.max(1, to - S.coord(nums[at + i], total)), total, size.pct ? 2 : 0);
                return;
            }
            const far = Math.max(px, from + 1);
            if (size.fromEnd) {
                nums[at + i + 2] = snapped(size, far, total, name, opts, guides);
                return;
            }
            const line = nearest(far, opts.lines && opts.lines[name], opts.reach || 0);
            let edge = far;
            if (line !== null && line > from) {
                guides.push({ axis: name, at: line });
                edge = line;
            } else if (opts.grid > 0)
                edge = size.pct ? from + Math.max(1, Math.round((far - from) / total * 100)) * total / 100 : Math.max(from + 1, Math.round(far / opts.grid) * opts.grid);
            nums[at + i + 2] = numAt(size, edge - from, total);
        };
        axis("l", "r", x, 0, b.x, b.x + b.w, w, "x");
        axis("t", "b", y, 1, b.y, b.y + b.h, h, "y");
    }
    return { spec: out, guides: guides };
}

// a selected part (one box of a rects:) moved by dx, dy: {spec, guides}
export function move(spec, sel, dx, dy, w, h, opts) {
    const out = clone(spec);
    const part = out.parts[sel.part];
    const guides = [];
    if (part.type === "poly") {
        const pts = pointsOf(part, w, h);
        const b = S.boundsOf([pts]);
        const shift = (d, lo, size, total, axis) => {
            d = limit(d, Math.min(0, -lo), Math.max(0, total - lo - size));
            for (const edge of [lo, lo + size, lo + size / 2]) {
                const line = nearest(edge + d, opts.lines && opts.lines[axis], opts.reach || 0);
                if (line !== null) {
                    guides.push({ axis: axis, at: line });
                    return line - edge;
                }
            }
            return opts.grid > 0 ? Math.round((lo + d) / opts.grid) * opts.grid - lo : d;
        };
        const sx = shift(dx, b.x, b.w, w, "x"), sy = shift(dy, b.y, b.h, h, "y");
        pts.forEach((p, i) => {
            part.nums[i * 2] = numAt(part.nums[i * 2], p.x + sx, w);
            part.nums[i * 2 + 1] = numAt(part.nums[i * 2 + 1], p.y + sy, h);
        });
        return { spec: out, guides: guides };
    }
    if (!part.nums.length || part.type === "cross")
        return { spec: out, guides: guides };
    const at = (part.type === "rects" ? Math.max(0, sel.item) : 0) * 4;
    const b = S.resolveBox(part.nums, at, w, h);
    const slide = (i, lo, size, d, total, axis) => {
        // (one that reaches past the far edge already is not pulled in)
        const top = Math.max(0, total - size, lo);
        let px = limit(lo + d, 0, top);
        let n = null;
        for (const edge of [0, size, size / 2]) {
            const line = nearest(px + edge, opts.lines && opts.lines[axis], opts.reach || 0);
            if (line !== null && line - edge >= 0 && line - edge <= top) {
                guides.push({ axis: axis, at: line });
                n = numAt(part.nums[i], line - edge, total);
                break;
            }
        }
        if (!n)
            n = snapped(part.nums[i], px, total, axis, { grid: opts.grid }, guides);
        part.nums[i] = n;
        px = S.coord(n, total);
        if (part.nums[i + 2].fromEnd)
            part.nums[i + 2] = numAt(part.nums[i + 2], px + size, total);
    };
    slide(at, b.x, b.w, dx, w, "x");
    slide(at + 1, b.y, b.h, dy, h, "y");
    return { spec: out, guides: guides };
}

// ---- points, boxes and parts ---------------------------------------------------

// a point put in after point `item`, at x, y, written as that one is
export function addPoint(spec, partIndex, item, x, y, w, h) {
    const out = clone(spec);
    const nums = out.parts[partIndex].nums;
    if (nums.length / 2 >= S.MAX_POINTS)
        return out;
    const i = item * 2;
    nums.splice(i + 2, 0, numAt(nums[i], x, w), numAt(nums[i + 1], y, h));
    return out;
}

export function removePoint(spec, partIndex, item) {
    const out = clone(spec);
    const nums = out.parts[partIndex].nums;
    if (nums.length > 6)
        nums.splice(item * 2, 2);
    return out;
}

export function addBox(spec, partIndex, w, h) {
    const out = clone(spec);
    const nums = out.parts[partIndex].nums;
    if (nums.length / 4 < S.MAX_RECTS)
        nums.push(...boxNums(freeSpot(spec, w, h)));
    return out;
}

export function removePart(spec, partIndex) {
    const out = clone(spec);
    out.parts.splice(partIndex, 1);
    if (!out.parts.some(p => p.type !== "hole"))
        out.parts = [{ type: "rect", nums: [] }].concat(out.parts.length ? out.parts : []);
    return out;
}

export function removeBox(spec, partIndex, item) {
    if (spec.parts[partIndex].nums.length <= 4)
        return removePart(spec, partIndex);
    const out = clone(spec);
    out.parts[partIndex].nums.splice(item * 4, 4);
    return out;
}

const px = v => ({ v: tidy(v, 0), pct: false, fromEnd: false });
const pc = v => ({ v: tidy(v, 2), pct: true, fromEnd: false });
const end = v => ({ v: v, pct: false, fromEnd: true });

function boxNums(b) {
    return [px(b.x), px(b.y), px(Math.max(1, b.w)), px(Math.max(1, b.h))];
}

// what a part covers, as one box
function cover(part, w, h) {
    if (part.type === "input")
        return { x: 0, y: 0, w: w, h: h };
    const boxes = part.type === "poly" ? [S.boundsOf([pointsOf(part, w, h)])] : boxesOf(part, w, h);
    return S.boundsOf(boxes.map(b => [{ x: b.x, y: b.y }, { x: b.x + b.w, y: b.y + b.h }]));
}

// a box where no part is yet, or in the middle when there is no such place
function freeSpot(spec, w, h) {
    const taken = [];
    for (const p of spec.parts)
        taken.push(...(p.type === "poly" || p.type === "input" ? [cover(p, w, h)] : boxesOf(p, w, h)));
    for (const share of [3, 4, 6]) {
        const bw = Math.round(w / share), bh = Math.round(h / share);
        for (let j = 0; j < share * 2 - 1; ++j)
            for (let i = 0; i < share * 2 - 1; ++i) {
                const b = { x: Math.min(w - bw, Math.round(i * bw / 2)), y: Math.min(h - bh, Math.round(j * bh / 2)), w: bw, h: bh };
                if (!taken.some(t => b.x < t.x + t.w && t.x < b.x + b.w && b.y < t.y + t.h && t.y < b.y + b.h))
                    return b;
            }
    }
    return { x: Math.round(w / 4), y: Math.round(h / 4), w: Math.round(w / 2), h: Math.round(h / 2) };
}

function polyIn(b) {
    return [
        px(b.x + b.w / 2), px(b.y), px(b.x + b.w), px(b.y + b.h), px(b.x), px(b.y + b.h)
    ];
}

// a part added at the end; a rectangle goes into the rects: there is
export function addPart(spec, type, w, h) {
    const out = clone(spec);
    if (out.off)
        return Object.assign(out, { off: false, parts: [fresh(type, { x: 0, y: 0, w: w, h: h })] });
    if (out.parts.length >= S.MAX_PARTS)
        return out;
    // beside the whole window nothing else shows, or fits: it makes way
    if (type !== "hole" && out.parts.length === 1 && out.parts[0].type === "rect")
        out.parts = [];
    const b = freeSpot(out, w, h);
    out.parts.push(fresh(type, type === "hole" ? { x: Math.round(w * 0.375), y: Math.round(h * 0.375), w: Math.round(w / 4), h: Math.round(h / 4) } : b));
    return out;
}

function fresh(type, b) {
    if (type === "poly")
        return { type: type, nums: polyIn(b) };
    if (type === "cross")
        return { type: type, nums: [pc(40), pc(40)] };
    if (type === "rects" || type === "hole" || type === "ellipse")
        return { type: type, nums: boxNums(b) };
    return { type: type, nums: [] };
}

// the far edge of a box as a position, written the way the box is where
// that says the same at every size, in px as it stands where it does not
function farEdge(at, size, total) {
    if (size.fromEnd)
        return { v: size.v, pct: size.pct, fromEnd: true };
    if (at.pct === size.pct && !at.fromEnd)
        return { v: tidy(at.v + size.v, 4), pct: at.pct, fromEnd: false };
    if (at.pct === size.pct && at.v >= size.v)
        return { v: tidy(at.v - size.v, 4), pct: at.pct, fromEnd: true };
    return px(S.coord(at, total) + S.sizeOf(size, total));
}

function boxAsPoly(nums, w, h) {
    const [x, y] = nums;
    const r = farEdge(x, nums[2], w), b = farEdge(y, nums[3], h);
    const c = n => Object.assign({}, n);
    return [c(x), c(y), c(r), c(y), c(r), c(b), c(x), c(b)];
}

const WHOLE = [px(0), px(0), end(0), end(0)];

// a part as another kind, covering the same place as far as that kind can
export function convert(spec, partIndex, type, w, h) {
    const out = clone(spec);
    const part = out.parts[partIndex];
    if (part.type === type)
        return out;
    const single = part.type === "rect" || (part.type === "ellipse" && !part.nums.length) ? WHOLE.map(n => Object.assign({}, n))
        : (part.type === "rects" || part.type === "ellipse" || part.type === "hole") && part.nums.length === 4 ? part.nums
        : null;
    const box = () => single || boxNums(cover(part, w, h));
    let nums = [];
    if (type === "rects") {
        if (part.type === "cross") {
            const [vw, hh] = part.nums;
            const middle = (n, total) => n.pct ? pc((100 - n.v) / 2) : px((total - n.v) / 2);
            nums = [middle(vw, w), px(0), Object.assign({}, vw), end(0), px(0), middle(hh, h), end(0), Object.assign({}, hh)];
        } else
            nums = box();
    } else if (type === "hole" || type === "ellipse")
        nums = type === "ellipse" && part.type === "rect" ? [] : box();
    else if (type === "cross")
        nums = [pc(40), pc(40)];
    else if (type === "poly") {
        if (part.type === "ellipse") {
            const b = cover(part, w, h);
            for (let k = 0; k < 24; ++k) {
                const a = Math.PI * 2 * k / 24 - Math.PI / 2;
                nums.push(pc((b.x + b.w / 2 * (1 + Math.cos(a))) / w * 100), pc((b.y + b.h / 2 * (1 + Math.sin(a))) / h * 100));
            }
        } else if (single)
            nums = boxAsPoly(single, w, h);
        else {
            const r = S.resolve({ parts: [part], off: false, mods: null }, w, h, null);
            const c = r.contours.length === 1 && r.contours[0].length <= S.MAX_POINTS ? r.contours[0] : null;
            if (c)
                for (const p of c)
                    nums.push(p.x === w ? end(0) : px(p.x), p.y === h ? end(0) : px(p.y));
            else
                nums = boxAsPoly(box(), w, h);
        }
    }
    out.parts[partIndex] = { type: type, nums: nums };
    // a hole needs something to be cut from
    if (out.parts.every(p => p.type === "hole"))
        out.parts.unshift({ type: "rect", nums: [] });
    return out;
}

// One corner of a poly: cut or rounded on its own. The language has one
// cut: or round: for the whole shape, so the corner is written as points:
// two for a cut, an arc's worth for a rounding. Each stays anchored to the
// edges the corner was.
export function bakeCorner(spec, partIndex, item, kind, amount, w, h, flatness) {
    const out = clone(spec);
    const part = out.parts[partIndex];
    const pts = pointsOf(part, w, h), n = pts.length;
    const p = pts[(item + n - 1) % n], v = pts[item], q = pts[(item + 1) % n];
    const lin = Math.hypot(v.x - p.x, v.y - p.y), lout = Math.hypot(q.x - v.x, q.y - v.y);
    if (!(amount > 0) || lin < 1e-6 || lout < 1e-6)
        return out;
    const ix = (v.x - p.x) / lin, iy = (v.y - p.y) / lin, ox = (q.x - v.x) / lout, oy = (q.y - v.y) / lout;
    const cr = ix * oy - iy * ox, dt = ix * ox + iy * oy;
    if (Math.abs(cr) < 1e-6)
        return out;
    const room = S.MAX_POINTS - n; // points that may still be added
    const tan = Math.abs(cr) / (1 + dt);
    const t = Math.min(kind === "round" ? amount * tan : amount, Math.min(lin, lout) / 2);
    const made = [{ x: v.x - ix * t, y: v.y - iy * t }];
    if (kind === "round" && room > 1) {
        const rho = t / tan, turn = Math.atan2(cr, dt);
        const sx = cr > 0 ? -iy : iy, sy = cr > 0 ? ix : -ix;
        const cx = made[0].x + sx * rho, cy = made[0].y + sy * rho;
        const a0 = Math.atan2(made[0].y - cy, made[0].x - cx);
        const steps = Math.min(S.arcSteps(rho, turn, flatness || S.FLATNESS), room);
        for (let k = 1; k < steps; ++k)
            made.push({ x: cx + rho * Math.cos(a0 + turn * k / steps), y: cy + rho * Math.sin(a0 + turn * k / steps) });
    }
    made.push({ x: v.x + ox * t, y: v.y + oy * t });
    if (made.length - 1 > room)
        return out;
    const nx = part.nums[item * 2], ny = part.nums[item * 2 + 1];
    const nums = [];
    for (const m of made)
        nums.push(numAt(nx, m.x, w, 2), numAt(ny, m.y, h, 2));
    part.nums.splice(item * 2, 2, ...nums);
    return out;
}

export function setMods(spec, kind, convex, concave) {
    const out = clone(spec);
    out.mods = kind === "none" ? null : { kind: kind, convex: limit(convex, 0, 1e6), concave: limit(concave, 0, 1e6) };
    return out;
}

// ---- sizes -----------------------------------------------------------------------

// the sizes between lo and hi ({w, h}) at which the shape is none, as
// [{w, h, error}], the first of each error
export function sweep(spec, lo, hi, regionAt, flatness) {
    const seen = {}, out = [];
    const STEPS = 6;
    for (let j = 0; j <= STEPS; ++j)
        for (let i = 0; i <= STEPS; ++i) {
            const w = Math.round(lo.w + (hi.w - lo.w) * i / STEPS), h = Math.round(lo.h + (hi.h - lo.h) * j / STEPS);
            const r = S.resolve(spec, w, h, regionAt ? regionAt(w, h) : null, flatness);
            if (r.error && !seen[r.error]) {
                seen[r.error] = true;
                out.push({ w: w, h: h, error: r.error });
            }
        }
    return out;
}

// boxes as text ("x,y,w,h;..."), as the app's input region would come out at
// w x h: whole px; null when the text is not boxes
export function regionFrom(text, w, h) {
    const p = S.parse("rects:" + text);
    if (p.error || p.spec.parts.length !== 1 || p.spec.mods)
        return null;
    return boxesOf(p.spec.parts[0], w, h).map(b => ({ x: Math.round(b.x), y: Math.round(b.y), w: Math.round(b.w), h: Math.round(b.h) }));
}

// ---- Lua --------------------------------------------------------------------------

export function luaString(s) {
    return "\"" + s.replace(/\\/g, "\\\\").replace(/"/g, "\\\"").replace(/\n/g, "\\n").replace(/\r/g, "\\r") + "\"";
}

// a class or title as Hyprland's matcher takes it: a name is matched as it
// stands, a text that already starts with ^ is taken as a pattern
export function pattern(value) {
    return value.startsWith("^") ? value : "^(" + value.replace(/[\\^$.|?*+()[\]{}]/g, "\\$&") + ")$";
}

// form: "spec"; "rule", as the README writes it; "set", for a running
// window. match: {field: "class" | "title", value}. size: {w, h} adds the
// line that floats the window at that size, or null.
export function luaText(form, text, match, size) {
    if (form === "spec")
        return text;
    const pat = pattern(match.value);
    if (form === "set")
        return "hl.plugin.hyprshapes.set(" + luaString(match.field + ":" + pat) + ", " + luaString(text) + ")";
    const m = "{ " + match.field + " = " + luaString(pat) + " }";
    return (size ? "hl.window_rule({ match = " + m + ", float = true, size = \"" + size.w + " " + size.h + "\" })\n" : "")
        + "hyprshapes.rule(" + m + ", " + luaString(text) + ")";
}

// the Lua string that starts at `at`: {text, end}, or null for none
function luaRead(s, at) {
    const long = /^\[(=*)\[/.exec(s.substring(at, at + 40));
    if (long) {
        const from = at + long[0].length, to = s.indexOf("]" + long[1] + "]", from);
        return to < 0 ? null : { text: s.substring(from, to), end: to + long[0].length };
    }
    const q = s[at];
    if (q !== "\"" && q !== "'")
        return null;
    let out = "";
    for (let i = at + 1; i < s.length; ++i) {
        if (s[i] === q)
            return { text: out, end: i + 1 };
        if (s[i] === "\\") {
            ++i;
            out += s[i] === "n" || s[i] === "t" || s[i] === "r" ? " " : s[i];
        } else
            out += s[i];
    }
    return null;
}

// the second argument of the call whose "(" is before `at`, when it is a string
function secondArgument(s, at) {
    let depth = 0, args = 0;
    for (let i = at; i < s.length && depth >= 0;) {
        const lua = luaRead(s, i);
        if (lua) {
            if (!depth && args === 1)
                return lua.text;
            i = lua.end;
            continue;
        }
        if (s.startsWith("--", i)) {
            const long = luaRead(s, i + 2), end = s.indexOf("\n", i);
            i = long && s[i + 2] === "[" ? long.end : end < 0 ? s.length : end;
            continue;
        }
        if ("({[".includes(s[i]))
            ++depth;
        else if (")}]".includes(s[i]))
            --depth;
        else if (s[i] === "," && !depth)
            ++args;
        ++i;
    }
    return null;
}

// the spec in a pasted text: a bare spec, or the one in the first rule() or
// set() line of some Lua; on one line, as the plugin's own examples are
export function specFromPaste(text) {
    const flat = s => s.replace(/\s+/g, " ").trim();
    if (/hyprshapes/.test(text)) {
        const calls = /\bhyprshapes\.(?:rule|set)\s*\(/g;
        for (let m = calls.exec(text); m; m = calls.exec(text)) {
            const spec = secondArgument(text, m.index + m[0].length);
            if (spec !== null)
                return flat(spec);
        }
        const field = /\bhyprshapes\s*=\s*(?=["'[])/.exec(text);
        const spec = field && luaRead(text, field.index + field[0].length);
        if (spec)
            return flat(spec.text);
    }
    // a spec copied with its quotes on
    const quoted = /^(["'])([^"']*)\1[,)]*$/.exec(text.trim());
    return flat(quoted ? quoted[2] : text);
}

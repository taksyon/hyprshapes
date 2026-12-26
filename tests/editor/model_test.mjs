// tests/editor/model_test.mjs
// What the editor does to a spec (editor/js/model.mjs), without a window:
//   node model_test.mjs
import { existsSync, readFileSync } from "node:fs";
import * as S from "../../editor/js/spec.mjs";
import * as M from "../../editor/js/model.mjs";
import { PLAIN, EXAMPLES } from "../../editor/js/presets.mjs";

let bad = 0, n = 0;
function is(got, want, what) {
    ++n;
    const a = JSON.stringify(got), b = JSON.stringify(want);
    if (a !== b) {
        ++bad;
        console.error("FAILED " + what + "\n    got  " + a + "\n    want " + b);
    }
}
const spec = t => {
    const p = S.parse(t);
    if (p.error)
        throw new Error(t + ": " + p.error);
    return p.spec;
};
const text = S.format;
const none = { lines: null, reach: 0, grid: 0 };
const W = 400, H = 300;
const find = (t, sel, kind, id) => {
    const s = spec(t);
    return M.handles(s, sel, W, H, S.resolve(s, W, H, null).sharp, 10).find(h => h.kind === kind && (h.which === id || h.item === id));
};
const drag = (t, sel, kind, id, x, y, opts) => text(M.drag(spec(t), find(t, sel, kind, id), x, y, W, H, opts || none).spec);
const poly = "poly:0 0,100% 0,-20 -30,0 50%", one = { part: 0, item: 0 };

// points keep the edge and the unit they are written in
is(drag(poly, one, "point", 0, 12.4, 7.6), "poly:12 8,100% 0,-20 -30,0 50%", "a point in px");
is(drag(poly, one, "point", 1, 300, 30), "poly:0 0,75% 30,-20 -30,0 50%", "a point in per cent");
is(drag(poly, one, "point", 2, 350, 200), "poly:0 0,100% 0,-50 -100,0 50%", "a point from the far edges");
is(drag(poly, one, "point", 2, 900, -50), "poly:0 0,100% 0,-0 -300,0 50%", "a point stays in the window");
is(drag(poly, one, "point", 0, 13, 7, { lines: null, reach: 0, grid: 8 }), "poly:16 8,100% 0,-20 -30,0 50%", "a point on the grid");
is(drag(poly, one, "point", 1, 301, 0, { lines: null, reach: 0, grid: 8 }), "poly:0 0,75% 0,-20 -30,0 50%", "per cent by whole ones");
{
    const s = spec(poly), h = find(poly, one, "point", 0);
    const r = M.drag(s, h, 197, 148, W, H, { lines: M.snapLines(s, one, W, H), reach: 5, grid: 8 });
    is(text(r.spec), "poly:200 150,100% 0,-20 -30,0 50%", "a point sticks to the middle");
    is(r.guides, [{ axis: "x", at: 200 }, { axis: "y", at: 150 }], "and says so");
}

// boxes
const box = "rects:10,20,100,50;-60,-40,40,-0";
is(drag(box, one, "box", "se", 150, 90), "rects:10,20,140,70;-60,-40,40,-0", "a box by its corner");
is(drag(box, one, "box", "w", 40, 0), "rects:40,20,70,50;-60,-40,40,-0", "a box by its left side");
is(drag(box, { part: 0, item: 1 }, "box", "nw", 300, 200), "rects:10,20,100,50;-100,-100,80,-0", "a box from the far edges");
is(drag(box, { part: 0, item: 1 }, "box", "s", 0, 280), "rects:10,20,100,50;-60,-40,40,-20", "a size reaching to the far edge");
is(drag("rects:10%,10%,50%,50%", one, "box", "e", 300, 0), "rects:10%,10%,65%,50%", "a size in per cent");
is(text(M.move(spec(box), one, 15, -50, W, H, none).spec), "rects:25,0,100,50;-60,-40,40,-0", "a box moved, held in the window");
is(text(M.move(spec("rects:10,20,-10,-20"), one, 5, 0, W, H, none).spec), "rects:15,20,-5,-20", "a reaching box keeps its width");
is(text(M.move(spec("poly:0 0,40 0,-300 25%"), { part: 0, item: -1 }, 10, 5, W, H, none).spec), "poly:10 5,50 5,-290 26.67%", "a polygon moved whole");
is(drag("cross:100,40%", one, "cross", "w", 275, 0), "cross:150,40%", "a cross's upright");
is(drag("cross:100,40%", one, "cross", "h", 0, 225), "cross:100,50%", "a cross's bar");
is(drag("rect cut:14", null, "mod", "convex", 10 / Math.SQRT2 + 30 / Math.SQRT2, 10 / Math.SQRT2 + 30 / Math.SQRT2), "rect cut:30", "the cut by its handle");
is(M.handles(spec("cross:30%,30% round:4/4"), null, W, H, S.resolve(spec("cross:30%,30%"), W, H, null).sharp, 10).map(h => h.which), ["convex", "concave"], "both kinds of corner have a handle");

// anchors: the same place, written another way, holds at this size
const re = (t, i, how) => text(M.reanchor(spec(t), 0, i, how, W, H));
is(re("rects:10,20,100,50", 0, { fromEnd: true }), "rects:-390,20,100,50", "from the right");
is(re("rects:10,20,100,50", 2, { fromEnd: true }), "rects:10,20,-290,50", "a size reaching");
is(re("rects:10,20,-290,50", 2, { fromEnd: false }), "rects:10,20,100,50", "and back");
is(re("rects:10,20,100,50", 2, { pct: true }), "rects:10,20,25%,50", "a size in per cent");
is(re("cross:100,40%", 0, { fromEnd: true }), "cross:100,40%", "a cross has no far edge");
is(re("poly:0 0,100 0,0 75", 5, { pct: true, fromEnd: true }), "poly:0 0,100 0,0 -75%", "both at once");

// points and parts
is(text(M.addPoint(spec("poly:0 0,100% 0,0 -0"), 0, 1, 200, 150, W, H)), "poly:0 0,100% 0,50% 150,0 -0", "a point added");
is(text(M.removePoint(spec("poly:0 0,9 0,9 9,0 9"), 0, 1)), "poly:0 0,9 9,0 9", "a point removed");
is(text(M.removePoint(spec("poly:0 0,9 0,9 9"), 0, 1)), "poly:0 0,9 0,9 9", "a triangle keeps its points");
is(text(M.removeBox(spec(box), 0, 0)), "rects:-60,-40,40,-0", "a box removed");
is(text(M.removePart(spec("ellipse | hole:9,9,9,9"), 0)), "rect | hole:9,9,9,9", "a hole is left something to be in");
is(M.hit(spec("rect | hole:10,10,50,50"), 20, 20, W, H), { part: 1, item: -1 }, "a hole is on top");
is(M.hit(spec(box), 390, 290, W, H), null, "nothing there");
is(M.hit(spec("ellipse"), 5, 5, W, H), null, "outside the ellipse");
for (const type of ["rects", "poly", "ellipse", "cross", "hole", "input"]) {
    const s = M.addPart(spec("rects:0,0,60,60"), type, W, H);
    const r = S.resolve(s, W, H, [{ x: 0, y: 0, w: 9, h: 9 }]);
    is([s.parts.length, S.parse(text(s)).error, r.error], [2, "", ""], "a " + type + " added");
}
is(text(M.addPart(spec("rect cut:4"), "poly", W, H)).replace(/:.*/, ""), "poly", "the whole window makes way");

// one kind into another, in the same place at every size where that can be
// said (a rectangle lies on whole px, a polygon need not)
const same = (a, b, what) => {
    for (const [w, h] of [[W, H], [500, 260], [333, 400]]) {
        const [u, v] = [a, b].map(t => S.resolve(spec(t), w, h, null).contours[0]);
        is(u.length === v.length && u.every((p, i) => Math.abs(p.x - v[i].x) < 0.6 && Math.abs(p.y - v[i].y) < 0.6), true, what + " at " + w + "x" + h);
    }
};
const as = (t, type) => text(M.convert(spec(t), 0, type, W, H));
is(as("rects:3,4,50,60", "hole"), "rect | hole:3,4,50,60", "a lone part made a hole");
is(as("rects:3,4,50,60 | rect", "hole"), "hole:3,4,50,60 | rect", "one beside others");
// one that hangs over the far edge is not pulled in by a nudge the other way
is(text(M.move(spec("rects:-20,40,200,50"), one, 1, 1, W, H, none).spec), "rects:-20,41,200,50", "an overhanging box");
is(text(M.move(spec("rects:-20,40,200,50"), one, -5, 0, W, H, none).spec), "rects:-25,40,200,50", "moved back in");
is(as("rect", "poly"), "poly:0 0,-0 0,-0 -0,0 -0", "the window as a polygon");
same("rect cut:9", as("rect cut:9", "poly"), "the window as a polygon");
same("rects:10%,20,30%,-15", as("rects:10%,20,30%,-15", "poly"), "a box as a polygon");
same("rects:-90,-80,50,30 round:6", as("rects:-90,-80,50,30 round:6", "poly"), "a far box as a polygon");
same("cross:30%,40%", as("cross:30%,40%", "rects"), "a cross as rectangles");
is(as("ellipse", "poly").split(",").length, 24, "an ellipse as points");
is(as("poly:10 10,50 10,50 70", "ellipse"), "ellipse:10,10,40,60", "a polygon as an ellipse");
is(as("rects:0,40,-0,-0;20,0,100,40", "poly"), "poly:20 0,120 0,120 40,-0 40,-0 -0,0 -0,0 40,20 40", "a plate as a polygon");

// one corner alone
is(text(M.bakeCorner(spec("poly:0 0,-0 0,-0 -0,0 -0"), 0, 1, "cut", 20, W, H)), "poly:0 0,-20 0,-0 20,-0 -0,0 -0", "one corner cut");
{
    const s = M.bakeCorner(spec("poly:0 0,-0 0,-0 -0,0 -0"), 0, 1, "round", 40, W, H);
    const c = S.resolve(s, W, H, null).contours[0];
    is(c.length > 8 && c.every(p => p.x < 360.1 || p.y > 39.9 || Math.abs(Math.hypot(p.x - 360, p.y - 40) - 40) < 0.05), true, "one corner rounded");
    is(S.boundsOf([S.resolve(s, 600, 500, null).contours[0]]), { x: 0, y: 0, w: 600, h: 500 }, "and it stays in its corner");
}

// the sample sizes, the input region
is(M.sweep(spec("ellipse:0,0,100,100 | ellipse:-100,0,100,100"), { w: 150, h: 100 }, { w: 400, h: 100 }, null).map(t => t.w), [150], "a size with no shape is found");
is(M.regionFrom("0,40,-0,-0;24,0,50%,40", 200, 100), [{ x: 0, y: 40, w: 200, h: 60 }, { x: 24, y: 0, w: 100, h: 40 }], "a region from text");
is(M.regionFrom("nonsense", 200, 100), null, "no region from nonsense");

// Lua, both ways
is(M.luaText("rule", "rect cut:14", { field: "class", value: "org.example.Plate" }, null), "hyprshapes.rule({ class = \"^(org\\\\.example\\\\.Plate)$\" }, \"rect cut:14\")", "the README's rule");
is(M.luaText("rule", "ellipse", { field: "title", value: "^(a|b)$" }, { w: 40, h: 30 }), "hl.window_rule({ match = { title = \"^(a|b)$\" }, float = true, size = \"40 30\" })\nhyprshapes.rule({ title = \"^(a|b)$\" }, \"ellipse\")", "a pattern, and the size");
is(M.luaText("set", "ellipse", { field: "class", value: "my-widget" }, null), "hl.plugin.hyprshapes.set(\"class:^(my-widget)$\", \"ellipse\")", "set()");
for (const form of ["rule", "set", "spec"])
    is(M.specFromPaste("  " + M.luaText(form, box + " cut:4", { field: "class", value: "a.b" }, { w: 1, h: 2 }) + "\n"), box + " cut:4", form + " pasted back");
is(M.specFromPaste("hl.window_rule({ match = M, hyprshapes = \"cross:1,2\", rounding = 0 })"), "cross:1,2", "a bare rule pasted");
for (const [lua, want] of [
    ["hyprshapes.rule({ class = 'x' }, 'rect cut:9')", "rect cut:9"],
    ["hyprshapes.rule({ class = \"^(a{2}b)$\" }, \"rect cut:8\")", "rect cut:8"],
    ["hyprshapes.rule({ class = \"a)\\\"b\" }, [[rect cut:7]], { opacity = 1 })", "rect cut:7"],
    ["hl.plugin.hyprshapes.set(nil, [==[off]==])", "off"],
    ["-- hyprshapes.rule(match, spec)\nhyprshapes.rule(M, --[[ it, \"x\" ]] \"ellipse\") -- \"no\"", "ellipse"],
    ["\"rect cut:6\",", "rect cut:6"],
    ["rect |\n  hole:1,1,9,9\n\tcut:3\n", "rect | hole:1,1,9,9 cut:3"],
    ["hyprshapes.rule({ class = \"x\" }, \"rect", "hyprshapes.rule({ class = \"x\" }, \"rect"]
])
    is(M.specFromPaste(lua), want, "pasted " + lua);
is(M.specFromPaste("hyprshapes.rule(M,\n    \"rects:0,0,9,9 cut:14\")"), "rects:0,0,9,9 cut:14", "a rule over two lines");

// the presets make shapes, and those of the examples are the examples' own
for (const p of PLAIN.concat(EXAMPLES))
    is([S.parse(p.spec).error, S.resolve(spec(p.spec), p.w, p.h, null).error, text(spec(p.spec))], ["", "", p.spec], "preset " + p.name);
for (const p of EXAMPLES) {
    const file = new URL("../../examples/" + p.dir + "/hyprland.lua", import.meta.url);
    if (!existsSync(file))
        continue;
    const lua = readFileSync(file, "utf8");
    is([M.specFromPaste(lua), /size = "(\d+ \d+)"/.exec(lua)[1]], [p.spec, p.w + " " + p.h], "preset " + p.name + " as in its example");
}

console.log("model: " + n + " checks, " + bad + " failed");
process.exit(bad ? 1 : 0);

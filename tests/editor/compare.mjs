// tests/editor/compare.mjs
// The editor's shape code (editor/js/spec.mjs) against the plugin's
// (src/shape/, built into the program given): the same specs at the same
// sizes have to be refused in the same words or come out as the same
// outlines. Also: a spec taken apart and written again is the same shape.
//   node compare.mjs PROGRAM [HOW MANY MADE UP]
//   node compare.mjs --write DIR [HOW MANY]   cases and the plugin's answers
//       as files, for engine.qml (needs PROGRAM as the last word)
import { spawnSync } from "node:child_process";
import { writeFileSync } from "node:fs";
import * as S from "../../editor/js/spec.mjs";
import { cases, line, mine, differ } from "./cases.mjs";

const args = process.argv.slice(2);
const dir = args[0] === "--write" ? args.splice(0, 2)[1] : null;
const list = cases(Number(args[1] || 4000));
const run = spawnSync(args[0], { input: list.map(line).join("\n") + "\n", encoding: "utf8", maxBuffer: 1 << 30 });
if (run.status !== 0) {
    console.error("compare: " + args[0] + " failed: " + (run.error || run.stderr));
    process.exit(1);
}
const answers = run.stdout.trimEnd().split("\n");
if (answers.length !== list.length) {
    console.error("compare: " + list.length + " cases, " + answers.length + " answers");
    process.exit(1);
}
if (dir) {
    writeFileSync(dir + "/cases.json", JSON.stringify(list));
    writeFileSync(dir + "/answers.json", "[" + answers.join(",") + "]");
}

let bad = 0, shapes = 0, refused = 0;
const report = (c, why) => {
    if (++bad <= 20)
        console.error("DIFFERS " + JSON.stringify(c.spec.substring(0, 300)) + " at " + c.w + "x" + c.h + " flatness " + c.flatness + "\n    " + why);
};
list.forEach((c, i) => {
    const theirs = JSON.parse(answers[i]), ours = mine(S, c);
    const why = differ(ours, theirs);
    if (why)
        report(c, "editor " + why.replace(" against ", ", plugin "));
    if (theirs.parse || theirs.error)
        ++refused;
    else
        ++shapes;
    if (!ours.parse) {
        const again = S.format(S.parse(c.spec).spec);
        const w = differ(mine(S, { ...c, spec: again }), ours);
        if (w)
            report(c, "written again as " + again.substring(0, 200) + ": " + w);
    }
});
console.log("compare: " + list.length + " cases (" + shapes + " shapes, " + refused + " refused), " + bad + " differ");
process.exit(bad ? 1 : 0);

// tests/editor/engine.qml
// compare.mjs's cases once more, by the JavaScript engine the editor really
// runs in (Qt's): reads cases.json and answers.json, which compare.mjs
// --write made, from the directory in the last argument.
//   QT_FORCE_STDERR_LOGGING=1 QML_XHR_ALLOW_FILE_READ=1 qml -platform offscreen engine.qml -- DIR
import QtQml
import "../../editor/js/spec.mjs" as Spec
import "cases.mjs" as Cases

QtObject {
    function read(name) {
        const x = new XMLHttpRequest();
        x.open("GET", "file://" + Qt.application.arguments[Qt.application.arguments.length - 1] + "/" + name, false);
        x.send();
        return JSON.parse(x.responseText);
    }
    Component.onCompleted: {
        let bad = 0, n = 0;
        try {
            const list = read("cases.json"), answers = read("answers.json");
            n = list.length;
            list.forEach((c, i) => {
                const why = Cases.differ(Cases.mine(Spec, c), answers[i]);
                if (why && ++bad <= 20)
                    console.warn("DIFFERS " + JSON.stringify(c.spec.substring(0, 300)) + " at " + c.w + "x" + c.h + ": " + why);
            });
        } catch (e) {
            console.warn("engine: " + e);
            bad = 1;
        }
        console.warn("engine: " + n + " cases in Qt's engine, " + bad + " differ");
        Qt.exit(bad || !n ? 1 : 0);
    }
}

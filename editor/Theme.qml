// editor/Theme.qml
// Colours and sizes, light and dark: the system's scheme until the user
// picks one ("", "light" or "dark").
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    property string choice: ""
    readonly property bool dark: choice ? choice === "dark" : Application.styleHints.colorScheme !== Qt.Light

    readonly property color stage: dark ? "#121317" : "#e9ebef"
    readonly property color panel: dark ? "#1a1c21" : "#fbfbfc"
    readonly property color raised: dark ? "#262930" : "#eceef2"
    readonly property color hover: dark ? "#31353e" : "#e0e3e9"
    readonly property color field: dark ? "#111216" : "#ffffff"
    readonly property color line: dark ? "#2d3038" : "#dadde4"
    readonly property color text: dark ? "#e8eaef" : "#1c1f26"
    readonly property color dim: dark ? "#969cab" : "#626978"
    readonly property color faint: dark ? "#5d6371" : "#9aa1af"
    readonly property color accent: dark ? "#6ea6ff" : "#2768e0"
    readonly property color inkOnAccent: dark ? "#0b1220" : "#ffffff"
    readonly property color accentSoft: Qt.alpha(accent, dark ? 0.18 : 0.12)
    readonly property color guide: dark ? "#ff6fa3" : "#d6246e"
    readonly property color second: dark ? "#ffc067" : "#c26a00"
    readonly property color error: dark ? "#ff8d85" : "#c4342b"
    readonly property color errorSoft: Qt.alpha(error, dark ? 0.14 : 0.1)

    readonly property int gap: 8
    readonly property int row: 28
    readonly property int radius: 7
    readonly property int small: 11
    readonly property int normal: 13
    readonly property string mono: "monospace"
}

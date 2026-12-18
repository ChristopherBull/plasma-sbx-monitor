import QtQuick
import org.kde.kirigami as Kirigami

// The widget's panel icon: one of the bundled whale designs, or the icon
// theme's Docker folder. Light or dark artwork is picked to suit the colours
// it is shown on, unless one is chosen.
Kirigami.Icon {
    id: panelIcon

    // "sandbox", "pulse" or "theme".
    property string design: "sandbox"
    // "auto", "light", "dark" or "monochrome".
    property string colours: "auto"

    readonly property bool monochrome: colours === "monochrome"
    readonly property bool darkBackground: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
    readonly property string variant: monochrome ? "symbolic" : colours === "light" || colours === "dark" ? colours : darkBackground ? "dark" : "light"

    source: design === "theme" ? (monochrome ? "folder-docker-symbolic" : "folder-docker") : Qt.resolvedUrl("../icons/whale-" + design + "-" + variant + ".svg")
    fallback: "package-x-generic"
    // Draws monochrome artwork in the text colour, like other panel icons.
    isMask: monochrome && design !== "theme"
    color: Kirigami.Theme.textColor
}

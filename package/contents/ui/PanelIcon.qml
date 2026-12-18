import QtQuick
import org.kde.kirigami as Kirigami

// The widget's panel icon: one of the bundled whale designs, or the icon
// theme's Docker folder. "auto" picks the light or dark artwork, in their own
// fixed colours, to suit the colours it is shown on. "theme" artwork takes its
// colours from the Plasma colour scheme instead.
Kirigami.Icon {
    id: panelIcon

    // "sandbox", "pulse" or "theme".
    property string design: "sandbox"
    // "auto", "light", "dark", "theme" or "monochrome". Ignored for the theme
    // icon, which is always the monochrome one.
    property string colours: "auto"

    readonly property bool monochrome: colours === "monochrome"
    readonly property bool darkBackground: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
    readonly property string variant: monochrome ? "symbolic" : colours === "light" || colours === "dark" || colours === "theme" ? colours : darkBackground ? "dark" : "light"

    source: design === "theme" ? "folder-docker-symbolic" : Qt.resolvedUrl("../icons/whale-" + design + "-" + variant + ".svg")
    fallback: "package-x-generic"
    // Draws monochrome artwork in the text colour, like other panel icons.
    isMask: monochrome && design !== "theme"
    color: Kirigami.Theme.textColor
}

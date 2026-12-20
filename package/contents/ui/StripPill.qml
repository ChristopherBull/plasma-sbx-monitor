import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

// Summary strip: "SBX 2" in a rounded outline. Used in the panel and as the
// preview on the settings page. Value colours are colour-scheme roles
// (positive, negative, disabled) or the user's chosen colour, never fixed.
// Static text only; it repaints only when a value changes.
Rectangle {
    id: pill

    property string label: "SBX"
    property string value
    property color valueColor
    // When set, shown instead of the value (e.g. an error emblem).
    property string icon
    // More label and value pairs after the first, e.g. one per computer:
    // [{ label, value, valueColor, icon }], where icon replaces the value.
    property var extras: []
    // The tallest the pill may be, e.g. the panel's thickness.
    property real maxHeight: Infinity

    implicitWidth: stripRow.implicitWidth + Kirigami.Units.smallSpacing * 3
    implicitHeight: Math.min(maxHeight, stripRow.implicitHeight + Math.round(Kirigami.Units.smallSpacing * 1.25))
    height: implicitHeight
    width: implicitWidth
    radius: height / 2
    // Matched to the system monitor strip: a recessed well (the panel shaded
    // 20% darker) with a faint outline of the theme's text colour at 15%.
    // Only the theme's own colours plus transparency, so it follows the scheme.
    color: Qt.rgba(0, 0, 0, 0.2)
    border.width: 1
    border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15)

    RowLayout {
        id: stripRow
        anchors.centerIn: parent
        spacing: Kirigami.Units.largeSpacing * 2

        PlasmaComponents.Label {
            text: pill.label
            textFormat: Text.PlainText
            font: Kirigami.Theme.smallFont
            opacity: 0.5
        }
        Kirigami.Icon {
            visible: pill.icon !== ""
            source: pill.icon
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
        }
        PlasmaComponents.Label {
            visible: pill.icon === "" && pill.value !== ""
            text: pill.value
            textFormat: Text.PlainText
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.bold: true
            color: pill.valueColor
        }
        Repeater {
            model: pill.extras
            delegate: RowLayout {
                id: extra
                required property var modelData
                spacing: Kirigami.Units.largeSpacing
                PlasmaComponents.Label {
                    text: extra.modelData.label
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    opacity: 0.5
                }
                Kirigami.Icon {
                    visible: !!extra.modelData.icon
                    source: extra.modelData.icon || ""
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                PlasmaComponents.Label {
                    visible: !extra.modelData.icon
                    text: extra.modelData.value
                    textFormat: Text.PlainText
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.bold: true
                    color: extra.modelData.valueColor
                }
            }
        }
    }
}

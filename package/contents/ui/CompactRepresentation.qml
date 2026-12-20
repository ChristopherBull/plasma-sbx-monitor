import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

MouseArea {
    id: compact

    required property var monitor
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool active: monitor.runningCount > 0 || monitor.errorText !== ""
    // The strip only fits a horizontal panel; vertical panels keep the icon.
    readonly property bool showStrip: Plasmoid.configuration.panelStyle === 1 && !vertical // qmllint disable missing-property
    readonly property Item shown: showStrip ? strip : row
    // Theme emblems: error when sbx is missing, warning for other failures.
    readonly property string errorIcon: monitor.sbxMissing ? "emblem-error" : "emblem-warning"

    Layout.minimumWidth: vertical ? 0 : shown.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.minimumHeight: vertical ? shown.implicitHeight + Kirigami.Units.smallSpacing * 2 : 0

    Accessible.role: Accessible.Button
    Accessible.name: monitor.toolTipMainText + ": " + monitor.summary

    property bool wasExpanded: false
    onPressed: wasExpanded = monitor.expanded
    onClicked: monitor.expanded = !wasExpanded

    GridLayout {
        id: row
        visible: !compact.showStrip
        anchors.centerIn: parent
        flow: compact.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rows: compact.vertical ? -1 : 1
        columns: compact.vertical ? 1 : -1
        rowSpacing: 0
        columnSpacing: Kirigami.Units.smallSpacing

        PanelIcon {
            readonly property int size: Math.min(Kirigami.Units.iconSizes.medium, compact.vertical ? compact.width : compact.height)
            Layout.preferredWidth: size
            Layout.preferredHeight: size
            Layout.alignment: Qt.AlignCenter
            design: Plasmoid.configuration.iconDesign // qmllint disable missing-property
            colours: Plasmoid.configuration.iconColours // qmllint disable missing-property
            opacity: compact.active && !compact.monitor.errorText ? 1 : 0.5

            // Error badge over the icon's corner.
            Kirigami.Icon {
                visible: compact.monitor.errorText !== ""
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Math.round(parent.width * 0.6)
                height: width
                source: compact.errorIcon
            }
        }
        PlasmaComponents.Label {
            Layout.alignment: Qt.AlignCenter
            visible: compact.active && !compact.monitor.errorText
            text: compact.monitor.runningCount
            textFormat: Text.PlainText
            font.bold: true
        }
    }

    StripPill {
        id: strip
        visible: compact.showStrip
        anchors.centerIn: parent
        maxHeight: compact.height
        icon: compact.monitor.errorText ? compact.errorIcon : ""
        value: compact.monitor.stripParts.value
        valueColor: compact.monitor.errorText ? Kirigami.Theme.negativeTextColor : value === "0" || !compact.active ? Kirigami.Theme.disabledTextColor : compact.runningColour
        // One label and count per computer, a warning emblem for one that failed.
        extras: compact.monitor.errorText ? [] : compact.monitor.stripParts.extras.map(part => ({
                    label: part.label,
                    value: part.value,
                    icon: part.failed ? "emblem-warning" : "",
                    valueColor: part.running ? compact.runningColour : Kirigami.Theme.disabledTextColor
                }))
    }
    readonly property color runningColour: Plasmoid.configuration.stripCustomColor ? Plasmoid.configuration.stripColor : Kirigami.Theme.positiveTextColor // qmllint disable missing-property
}

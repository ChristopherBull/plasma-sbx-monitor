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
    readonly property bool showStrip: Plasmoid.configuration.panelStyle === 1 && !vertical
    readonly property Item shown: showStrip ? strip : row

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

        Kirigami.Icon {
            readonly property int size: Math.min(Kirigami.Units.iconSizes.medium,
                                                 compact.vertical ? compact.width : compact.height)
            Layout.preferredWidth: size
            Layout.preferredHeight: size
            Layout.alignment: Qt.AlignCenter
            source: Plasmoid.icon
            fallback: "package-x-generic"
            opacity: compact.active ? 1 : 0.5
        }
        PlasmaComponents.Label {
            Layout.alignment: Qt.AlignCenter
            visible: compact.active
            text: compact.monitor.errorText ? "!" : compact.monitor.runningCount
            textFormat: Text.PlainText
            font.bold: true
        }
    }

    // Summary strip: "SBX 2  CPU 8  MEM 15.6G" in a rounded outline. Value colours
    // are colour-scheme roles (positive, visited link, neutral, negative), never fixed.
    // Static text only; it repaints only when a value changes.
    Rectangle {
        id: strip
        visible: compact.showStrip
        anchors.centerIn: parent
        implicitWidth: stripRow.implicitWidth + Kirigami.Units.largeSpacing * 2
        implicitHeight: Math.min(compact.height, stripRow.implicitHeight + Kirigami.Units.smallSpacing * 2)
        height: implicitHeight
        width: implicitWidth
        radius: height / 2
        // Theme colours only: a faint fill and an outline blended from the text colour.
        color: Qt.rgba(Kirigami.Theme.alternateBackgroundColor.r, Kirigami.Theme.alternateBackgroundColor.g,
                       Kirigami.Theme.alternateBackgroundColor.b, 0.4)
        border.width: 1
        border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.25)

        readonly property var totals: compact.monitor.totals
        readonly property bool resourcesOn: Plasmoid.configuration.showResources
        readonly property bool haveTotals: compact.monitor.runningCount > 0 && totals.known > 0

        RowLayout {
            id: stripRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.largeSpacing

            StripItem {
                label: "SBX"
                value: compact.monitor.errorText ? "!" : String(compact.monitor.runningCount)
                valueColor: compact.monitor.errorText ? Kirigami.Theme.negativeTextColor
                          : compact.active ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
            }
            StripItem {
                visible: strip.resourcesOn && Plasmoid.configuration.stripShowCpus && compact.monitor.runningCount > 0
                label: "CPU"
                value: strip.haveTotals ? String(strip.totals.cpus) : "…"
                valueColor: Kirigami.Theme.visitedLinkColor
            }
            StripItem {
                visible: strip.resourcesOn && Plasmoid.configuration.stripShowMemory && compact.monitor.runningCount > 0
                label: "MEM"
                value: strip.haveTotals ? (strip.totals.memKiB / 1048576).toFixed(1) + "G" : "…"
                valueColor: Kirigami.Theme.neutralTextColor
            }
        }
    }

    component StripItem: RowLayout {
        id: stripItem
        property string label
        property string value
        property color valueColor
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents.Label {
            text: stripItem.label
            textFormat: Text.PlainText
            opacity: 0.6
        }
        PlasmaComponents.Label {
            text: stripItem.value
            textFormat: Text.PlainText
            font.bold: true
            color: stripItem.valueColor
        }
    }
}

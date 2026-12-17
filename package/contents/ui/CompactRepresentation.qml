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
    // Shrink to nothing when hidden while idle, except in edit mode or while configuring,
    // so the widget disappears even where the panel ignores the hidden status.
    readonly property bool collapsed: monitor.idleHidden && !monitor.editMode && !Plasmoid.userConfiguring

    visible: !collapsed
    Layout.minimumWidth: collapsed || vertical ? 0 : shown.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.minimumHeight: collapsed || !vertical ? 0 : shown.implicitHeight + Kirigami.Units.smallSpacing * 2
    Layout.preferredWidth: collapsed ? 0 : -1
    Layout.preferredHeight: collapsed ? 0 : -1
    Layout.maximumWidth: collapsed ? 0 : Number.POSITIVE_INFINITY
    Layout.maximumHeight: collapsed ? 0 : Number.POSITIVE_INFINITY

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

    // Summary strip: "SBX 2" in a rounded outline, with room for more items later. Value colours
    // are colour-scheme roles (positive, negative, disabled), never fixed.
    // Static text only; it repaints only when a value changes.
    Rectangle {
        id: strip
        visible: compact.showStrip
        anchors.centerIn: parent
        implicitWidth: stripRow.implicitWidth + Kirigami.Units.smallSpacing * 3
        implicitHeight: Math.min(compact.height, stripRow.implicitHeight + Math.round(Kirigami.Units.smallSpacing * 1.25))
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
            spacing: Kirigami.Units.largeSpacing

            StripItem {
                label: "SBX"
                value: compact.monitor.errorText ? "!" : String(compact.monitor.runningCount)
                valueColor: compact.monitor.errorText ? Kirigami.Theme.negativeTextColor
                          : !compact.active ? Kirigami.Theme.disabledTextColor
                          : Plasmoid.configuration.stripCustomColor ? Plasmoid.configuration.stripColor
                          : Kirigami.Theme.positiveTextColor
            }
        }
    }

    component StripItem: RowLayout {
        id: stripItem
        property string label
        property string value
        property color valueColor
        spacing: Kirigami.Units.largeSpacing * 2

        PlasmaComponents.Label {
            text: stripItem.label
            textFormat: Text.PlainText
            font: Kirigami.Theme.smallFont
            opacity: 0.5
        }
        PlasmaComponents.Label {
            text: stripItem.value
            textFormat: Text.PlainText
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.bold: true
            color: stripItem.valueColor
        }
    }
}

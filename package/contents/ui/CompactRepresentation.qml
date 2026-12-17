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

    Layout.minimumWidth: vertical ? 0 : row.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.minimumHeight: vertical ? row.implicitHeight + Kirigami.Units.smallSpacing * 2 : 0

    Accessible.role: Accessible.Button
    Accessible.name: monitor.toolTipMainText + ": " + monitor.summary

    property bool wasExpanded: false
    onPressed: wasExpanded = monitor.expanded
    onClicked: monitor.expanded = !wasExpanded

    GridLayout {
        id: row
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
}

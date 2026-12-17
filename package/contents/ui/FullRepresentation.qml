import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras

PlasmaExtras.Representation {
    id: full

    required property var monitor

    Layout.minimumWidth: Kirigami.Units.gridUnit * 16
    Layout.minimumHeight: Kirigami.Units.gridUnit * 10
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredHeight: Kirigami.Units.gridUnit * 16
    Layout.maximumWidth: Kirigami.Units.gridUnit * 40
    // Fixed implicit size, so long names or paths can't widen the popup's content
    // beyond the popup itself.
    implicitWidth: Kirigami.Units.gridUnit * 22
    implicitHeight: Kirigami.Units.gridUnit * 16
    collapseMarginsHint: true

    Component.onCompleted: monitor.detailsVisible = visible
    onVisibleChanged: monitor.detailsVisible = visible

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            Kirigami.Heading {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                level: 4
                text: full.monitor.summary
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
            PlasmaComponents.ToolButton {
                icon.name: "view-refresh"
                text: i18n("Refresh")
                display: PlasmaComponents.AbstractButton.IconOnly
                onClicked: full.monitor.refresh()
            }
        }
    }

    PlasmaComponents.ScrollView {
        anchors.fill: parent
        // Keep the list exactly as wide as the view; no horizontal overflow.
        contentWidth: availableWidth

        contentItem: ListView {
            id: list
            clip: true
            model: full.monitor.sandboxes

            delegate: PlasmaComponents.ItemDelegate {
                id: item
                required property var modelData
                readonly property bool isRunning: modelData.status === "running"

                width: ListView.view.width
                hoverEnabled: false
                down: false

                contentItem: ColumnLayout {
                    spacing: 0
                    opacity: item.isRunning ? 1 : 0.6

                    RowLayout {
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: item.modelData.name
                            textFormat: Text.PlainText
                            font.bold: item.isRunning
                            elide: Text.ElideRight
                        }
                        PlasmaComponents.Label {
                            text: item.modelData.status
                            textFormat: Text.PlainText
                            color: item.isRunning ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor
                        }
                    }
                    Detail { text: full.monitor.resourceText(item.modelData) }
                    Detail { text: item.modelData.ports.length ? i18n("Ports: %1", item.modelData.ports.join(", ")) : "" }
                    Detail {
                        text: [item.modelData.agent, item.modelData.workspace].filter(Boolean).join(" · ")
                        elide: Text.ElideMiddle
                    }
                }
            }

            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                visible: list.count === 0
                iconName: full.monitor.errorText ? "dialog-warning" : "folder-docker-symbolic"
                text: full.monitor.errorText ? full.monitor.summary
                    : full.monitor.loaded ? i18n("No sandboxes") : i18n("Checking…")
                explanation: full.monitor.errorText
            }
        }
    }

    component Detail: PlasmaComponents.Label {
        Layout.fillWidth: true
        visible: text !== ""
        textFormat: Text.PlainText
        font: Kirigami.Theme.smallFont
        opacity: 0.8
        elide: Text.ElideRight
    }
}

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid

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
                readonly property bool isStopped: !isRunning && modelData.status !== ""
                readonly property string busyState: full.monitor.busy[modelData.name] || ""
                readonly property string actionError: full.monitor.actionErrors[modelData.name] || ""
                property bool confirmingRemove: false

                width: ListView.view.width
                hoverEnabled: false
                down: false

                onBusyStateChanged: if (busyState) confirmingRemove = false

                contentItem: ColumnLayout {
                    spacing: 0

                    ColumnLayout {
                        Layout.fillWidth: true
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
                            PlasmaComponents.BusyIndicator {
                                visible: item.busyState !== ""
                                running: visible
                                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            }
                            PlasmaComponents.Label {
                                text: {
                                    switch (item.busyState) {
                                    case "starting": return i18n("starting…");
                                    case "stopping": return i18n("stopping…");
                                    case "removing": return i18n("removing…");
                                    }
                                    return item.modelData.status;
                                }
                                textFormat: Text.PlainText
                                color: item.busyState ? Kirigami.Theme.highlightColor
                                     : item.isRunning ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor
                            }
                        }
                        Detail { text: full.monitor.resourceText(item.modelData) }
                        Detail { text: item.modelData.ports.length ? i18n("Ports: %1", item.modelData.ports.join(", ")) : "" }
                        Detail {
                            text: [item.modelData.agent, item.modelData.workspace].filter(Boolean).join(" · ")
                            elide: Text.ElideMiddle
                        }
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        visible: item.actionError !== ""
                        text: item.actionError
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.negativeTextColor
                        elide: Text.ElideRight
                    }

                    // Start · Stop · Open in VS Code · Terminal · Remove
                    RowLayout {
                        visible: !item.confirmingRemove
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        spacing: 0

                        ActionButton {
                            visible: !item.isRunning
                            iconName: "media-playback-start"
                            available: item.isStopped && !item.busyState
                            tip: available ? i18n("Start %1", item.modelData.name) : ""
                            onTriggered: full.monitor.startSandbox(item.modelData)
                        }
                        // While running, Start becomes a green status indicator.
                        StatusSlot {
                            visible: item.isRunning
                            tip: i18n("%1 is running", item.modelData.name)
                        }
                        ActionButton {
                            iconName: "media-playback-stop"
                            available: item.isRunning && !item.busyState
                            tip: available ? i18n("Stop %1", item.modelData.name) : ""
                            onTriggered: full.monitor.stopSandbox(item.modelData)
                        }
                        ActionButton {
                            iconName: "code-context"
                            available: item.isRunning && !item.busyState && full.monitor.sshReady && full.monitor.codeAvailable
                            tip: !full.monitor.sshReady ? i18n("SSH to sandboxes is not set up. Run: sbx setup ssh")
                               : !full.monitor.codeAvailable ? i18n("VS Code's code command was not found")
                               : !item.isRunning ? i18n("Start %1 to open it in VS Code", item.modelData.name)
                               : item.busyState ? "" : i18n("Open %1 in VS Code", item.modelData.name)
                            onTriggered: full.monitor.openInEditor(item.modelData)
                        }
                        ActionButton {
                            // Monochrome terminal action icon; "utilities-terminal" is a colourful app icon.
                            iconName: "dialog-scripts"
                            available: item.isRunning && !item.busyState
                            tip: !item.isRunning ? i18n("Start %1 to open a terminal in it", item.modelData.name)
                               : item.busyState ? "" : i18n("Open a terminal in %1", item.modelData.name)
                            onTriggered: full.monitor.openTerminal(item.modelData)
                        }
                        ActionButton {
                            iconName: "edit-delete"
                            danger: true
                            available: item.isStopped && !item.busyState
                            tip: item.isRunning ? i18n("Stop %1 first to remove it", item.modelData.name)
                               : available ? i18n("Remove %1", item.modelData.name) : ""
                            onTriggered: item.confirmingRemove = true
                        }
                    }

                    RowLayout {
                        visible: item.confirmingRemove
                        Layout.topMargin: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: i18n("Remove this sandbox? Your workspace files stay.")
                            textFormat: Text.PlainText
                            font: Kirigami.Theme.smallFont
                            wrapMode: Text.Wrap
                        }
                        PlasmaComponents.Button {
                            text: i18n("Remove")
                            icon.name: "edit-delete"
                            onClicked: {
                                item.confirmingRemove = false;
                                full.monitor.removeSandbox(item.modelData);
                            }
                        }
                        PlasmaComponents.Button {
                            text: i18n("Cancel")
                            onClicked: item.confirmingRemove = false
                        }
                    }
                }
            }

            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                visible: list.count === 0 && !full.monitor.sbxMissing
                iconName: full.monitor.errorText ? "dialog-warning" : "folder-docker-symbolic"
                text: full.monitor.errorText ? full.monitor.summary
                    : full.monitor.loaded ? i18n("No sandboxes") : i18n("Checking…")
                explanation: full.monitor.errorText
            }

            // sbx is not installed, or Plasma can't find it.
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                visible: full.monitor.sbxMissing
                spacing: Kirigami.Units.largeSpacing

                Kirigami.Icon {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                    Layout.preferredHeight: Kirigami.Units.iconSizes.huge
                    source: "dialog-error"
                }
                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 3
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: i18n("Docker Sandboxes (sbx) not found")
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    // Commands styled like Markdown code: fixed-width font on a faint
                    // background blended from the theme's own colours, with a hair space on the left only (the monospace glyphs already
                    // leave a little room on the right). Rich text is
                    // needed for the background; StyledText has no background support.
                    textFormat: Text.RichText
                    function code(command) {
                        const bg = Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor,
                                                                          Kirigami.Theme.textColor, 0.15);
                        return "<span style=\"font-family: '" + Kirigami.Theme.fixedWidthFont.family
                            + "', monospace; background-color: " + Qt.rgba(bg.r, bg.g, bg.b, 1)
                            + ";\">&#8202;" + command + "</span>";
                    }
                    text: i18n("Install the %1 command line tool and sign in. If it is already installed, give its full path in this widget's settings (run %2 in a terminal to find it).",
                               code("sbx"), code("type -p sbx"))
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    // Fixed row height, so nothing above can move when a button is pressed.
                    Layout.preferredHeight: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing * 3
                    Layout.maximumHeight: Layout.preferredHeight

                    SetupButton {
                        icon.name: "internet-services"
                        text: i18n("Installation guide")
                        onClicked: Qt.openUrlExternally(full.monitor.installUrl)
                    }
                    SetupButton {
                        icon.name: "configure"
                        text: i18n("Settings…")
                        onClicked: Plasmoid.internalAction("configure").trigger()
                    }
                }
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

    // A flat icon button. The tooltip sits on a wrapper so it also shows while the
    // button is disabled, explaining why. Danger buttons turn red on hover.
    component ActionButton: Item {
        id: action
        property string iconName
        property string tip
        property bool danger: false
        // Not `enabled`: disabling this wrapper would also disable the tooltip's hover.
        property bool available: true
        signal triggered()

        implicitWidth: button.implicitWidth
        implicitHeight: button.implicitHeight

        PlasmaComponents.ToolButton {
            id: button
            anchors.fill: parent
            enabled: action.available
            icon.name: action.iconName
            icon.color: action.danger && hovered ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            display: PlasmaComponents.AbstractButton.IconOnly
            text: action.tip
            onClicked: action.triggered()
        }
        HoverHandler { id: hover }
        PlasmaComponents.ToolTip {
            text: action.tip
            visible: hover.hovered && action.tip !== ""
        }
    }

    component StatusSlot: Item {
        id: slot
        property string tip
        implicitWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 4
        implicitHeight: implicitWidth

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.small
            height: width
            source: "media-playback-start"
            color: Kirigami.Theme.positiveTextColor
            isMask: true
        }
        HoverHandler { id: slotHover }
        PlasmaComponents.ToolTip {
            text: slot.tip
            visible: slotHover.hovered
        }
    }

    // Plasma's button frame changes size when pressed on some themes, which moved the
    // message, so these buttons draw their own frame from theme colours instead:
    // fixed size, a visible outline at rest, highlight colour on hover.
    component SetupButton: PlasmaComponents.Button {
        id: setupButton
        leftPadding: Kirigami.Units.largeSpacing
        rightPadding: Kirigami.Units.largeSpacing
        topPadding: Kirigami.Units.smallSpacing * 1.5
        bottomPadding: Kirigami.Units.smallSpacing * 1.5
        implicitWidth: implicitContentWidth + leftPadding + rightPadding
        implicitHeight: implicitContentHeight + topPadding + bottomPadding

        background: Rectangle {
            readonly property color text: Kirigami.Theme.textColor
            readonly property color accent: Kirigami.Theme.highlightColor
            radius: Kirigami.Units.cornerRadius
            color: setupButton.down ? Qt.rgba(accent.r, accent.g, accent.b, 0.35)
                 : setupButton.hovered ? Qt.rgba(accent.r, accent.g, accent.b, 0.2)
                 : Qt.rgba(text.r, text.g, text.b, 0.08)
            border.width: 1
            border.color: setupButton.hovered || setupButton.visualFocus ? accent
                        : Qt.rgba(text.r, text.g, text.b, 0.3)
        }
    }
}

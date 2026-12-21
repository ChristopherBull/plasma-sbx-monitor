import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid

PlasmaExtras.Representation {
    id: full

    required property var monitor

    Layout.minimumWidth: Kirigami.Units.gridUnit * 16
    // Plasma saves the popup size on every close and restores it, ignoring the preferred
    // height from then on. Pinning minimum and maximum height to the content makes the
    // popup follow the list anyway. Width stays user-resizable.
    Layout.minimumHeight: pinnedMinHeight
    Layout.maximumHeight: pinnedMaxHeight
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredHeight: contentFitHeight
    Layout.maximumWidth: Kirigami.Units.gridUnit * 40
    // Fixed implicit width, so long names or paths can't widen the popup's content
    // beyond the popup itself. Height follows the list, up to a cap, then scrolls.
    implicitWidth: Kirigami.Units.gridUnit * 22
    implicitHeight: contentFitHeight
    readonly property int contentFitHeight: {
        const head = (header ? header.implicitHeight : 0) + (footer && footer.visible ? footer.implicitHeight : 0);
        const content = list.contentHeight + list.topMargin + list.bottomMargin;
        const body = list.count > 0 || showLoginHelp ? content : Kirigami.Units.gridUnit * 12;
        return Math.max(Kirigami.Units.gridUnit * 8, Math.min(heightCap, head + body));
    }
    // Up to three quarters of the screen, and never less than 30 grid units.
    readonly property int heightCap: Math.max(Kirigami.Units.gridUnit * 30, Math.round(Screen.height * 0.75))
    // The popup passes each limit to the compositor as soon as it changes. If the minimum
    // ever overtakes the maximum, even briefly, the window can keep its old height and the
    // list gets a scrollbar. So raise the maximum first when growing, and lower the minimum
    // first when shrinking. Growing happens, for example, when the panel floats and the
    // header gains the popup's top margin.
    property int pinnedMinHeight: 0
    property int pinnedMaxHeight: 0
    function pinHeight() {
        const h = contentFitHeight;
        if (h > pinnedMaxHeight) {
            pinnedMaxHeight = h;
            pinnedMinHeight = h;
        } else {
            pinnedMinHeight = h;
            pinnedMaxHeight = h;
        }
    }
    onContentFitHeightChanged: pinHeight()
    collapseMarginsHint: true

    // True while the popup (or the full view on the desktop) is on screen. In a panel
    // popup the item itself stays visible after closing; only its window is hidden.
    readonly property bool onScreen: visible && Window.visibility !== Window.Hidden

    Component.onCompleted: {
        pinHeight();
        reorder();
        monitor.detailsVisible = onScreen;
    }
    onOnScreenChanged: {
        if (onScreen) {
            reorder();
            reorderPending = true;
        }
        monitor.detailsVisible = onScreen;
    }

    // Cards are put in order when the popup opens, and after a listing only while the
    // pointer is outside the popup, so a card never jumps away from under the cursor
    // (say, right after pressing Stop with "running first" on). New sandboxes go last
    // until then. The filter always applies at once.
    // qmllint disable missing-property
    readonly property string sortOrder: Plasmoid.configuration.sortOrder
    readonly property bool runningFirst: Plasmoid.configuration.runningFirst
    readonly property string statusFilter: Plasmoid.configuration.statusFilter
    // qmllint enable missing-property
    property var order: []
    property bool reorderPending: false
    onSortOrderChanged: reorder()
    onRunningFirstChanged: reorder()

    function reorder() {
        order = monitor.sortedKeys(monitor.sandboxes);
    }

    Connections {
        target: full.monitor
        function onListed() {
            if (full.reorderPending || !pointer.hovered) {
                full.reorderPending = false;
                full.reorder();
            }
        }
    }
    HoverHandler {
        id: pointer
    }

    // A refused login has its own advice, so it is listed even when nothing else is.
    readonly property bool showLoginHelp: monitor.failedHosts.some(host => !!monitor.loginProblems[host])
    readonly property var listedFailures: !monitor.errorText || showLoginHelp ? monitor.failedHosts : []

    // Grouped by computer, in the order of the settings, then sorted within each.
    readonly property var ordered: {
        const byKey = {};
        for (const s of monitor.sandboxes) {
            byKey[s.key] = s;
        }
        const known = order.filter(key => byKey[key]).map(key => byKey[key]);
        const all = known.concat(monitor.sandboxes.filter(s => !order.includes(s.key)));
        if (!grouped) {
            return all;
        }
        return monitor.hosts.reduce((list, host) => list.concat(all.filter(s => s.host === host)), []);
    }
    // Cards are grouped under a heading per computer once any SSH host is set up.
    readonly property bool grouped: monitor.hasRemoteHosts
    readonly property var shown: statusFilter === "running" ? ordered.filter(s => s.status === "running") : statusFilter === "stopped" ? ordered.filter(s => s.status !== "running") : ordered
    readonly property int hiddenCount: monitor.sandboxes.length - shown.length
    readonly property int stoppedCount: monitor.sandboxes.length - monitor.runningCount
    readonly property string hiddenText: statusFilter === "running" ? i18np("%1 stopped sandbox hidden by filter", "%1 stopped sandboxes hidden by filter", hiddenCount) : i18np("%1 running sandbox hidden by filter", "%1 running sandboxes hidden by filter", hiddenCount)

    function setConfig(key, value) {
        Plasmoid.configuration[key] = value;
    }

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
                id: sortButton
                icon.name: "view-sort"
                text: i18n("Sort")
                display: PlasmaComponents.AbstractButton.IconOnly
                down: sortMenu.status === PlasmaExtras.Menu.Open
                onClicked: sortMenu.openRelative()

                // Items in an exclusive group show as radio buttons.
                PlasmaCore.ActionGroup {
                    id: sortGroup
                }
                PlasmaExtras.Menu {
                    id: sortMenu
                    visualParent: sortButton
                    placement: PlasmaExtras.Menu.BottomPosedRightAlignedPopup
                    PlasmaExtras.MenuItem {
                        section: true
                        text: i18n("Sort by")
                    }
                    PlasmaExtras.MenuItem {
                        action: PlasmaCore.Action {
                            text: i18n("Recently used")
                            checkable: true
                            checked: full.sortOrder === "recent"
                            actionGroup: sortGroup
                            onTriggered: full.setConfig("sortOrder", "recent")
                        }
                    }
                    PlasmaExtras.MenuItem {
                        action: PlasmaCore.Action {
                            text: i18n("Name (A–Z)")
                            checkable: true
                            checked: full.sortOrder === "name"
                            actionGroup: sortGroup
                            onTriggered: full.setConfig("sortOrder", "name")
                        }
                    }
                    PlasmaExtras.MenuItem {
                        action: PlasmaCore.Action {
                            text: i18n("Newest first")
                            checkable: true
                            checked: full.sortOrder === "newest"
                            actionGroup: sortGroup
                            onTriggered: full.setConfig("sortOrder", "newest")
                        }
                    }
                    PlasmaExtras.MenuItem {
                        action: PlasmaCore.Action {
                            text: i18n("Oldest first")
                            checkable: true
                            checked: full.sortOrder === "oldest"
                            actionGroup: sortGroup
                            onTriggered: full.setConfig("sortOrder", "oldest")
                        }
                    }
                    PlasmaExtras.MenuItem {
                        separator: true
                    }
                    PlasmaExtras.MenuItem {
                        checkable: true
                        checked: full.runningFirst
                        text: i18n("Running sandboxes first")
                        onClicked: full.setConfig("runningFirst", !full.runningFirst)
                    }
                }
            }
            PlasmaComponents.ToolButton {
                id: filterButton
                readonly property bool active: full.statusFilter === "running" || full.statusFilter === "stopped"
                icon.name: "view-filter"
                icon.color: active ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                text: active ? (full.statusFilter === "running" ? i18n("Filter: running only") : i18n("Filter: stopped only")) : i18n("Filter")
                display: PlasmaComponents.AbstractButton.IconOnly
                // Shown pressed while a filter is on, with a dot like a notification badge.
                checked: active
                down: filterMenu.status === PlasmaExtras.Menu.Open
                onClicked: filterMenu.openRelative()

                Rectangle {
                    visible: filterButton.active
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Kirigami.Units.smallSpacing
                    width: Kirigami.Units.smallSpacing * 1.5
                    height: width
                    radius: width / 2
                    color: Kirigami.Theme.highlightColor
                }

                PlasmaCore.ActionGroup {
                    id: filterGroup
                }
                PlasmaExtras.Menu {
                    id: filterMenu
                    visualParent: filterButton
                    placement: PlasmaExtras.Menu.BottomPosedRightAlignedPopup
                    PlasmaExtras.MenuItem {
                        section: true
                        text: i18n("Show")
                    }
                    PlasmaExtras.MenuItem {
                        action: PlasmaCore.Action {
                            text: i18n("All sandboxes (%1)", full.monitor.sandboxes.length)
                            checkable: true
                            checked: full.statusFilter === "all"
                            actionGroup: filterGroup
                            onTriggered: full.setConfig("statusFilter", "all")
                        }
                    }
                    PlasmaExtras.MenuItem {
                        action: PlasmaCore.Action {
                            text: i18n("Running only (%1)", full.monitor.runningCount)
                            checkable: true
                            checked: full.statusFilter === "running"
                            actionGroup: filterGroup
                            onTriggered: full.setConfig("statusFilter", "running")
                        }
                    }
                    PlasmaExtras.MenuItem {
                        action: PlasmaCore.Action {
                            text: i18n("Stopped only (%1)", full.stoppedCount)
                            checkable: true
                            checked: full.statusFilter === "stopped"
                            actionGroup: filterGroup
                            onTriggered: full.setConfig("statusFilter", "stopped")
                        }
                    }
                }
            }
            PlasmaComponents.ToolButton {
                icon.name: "view-refresh"
                text: i18n("Refresh")
                display: PlasmaComponents.AbstractButton.IconOnly
                onClicked: full.monitor.refresh()
            }
        }
    }

    // Says what the filter hides, with a one-click way back to everything.
    footer: PlasmaExtras.PlasmoidHeading {
        position: PlasmaExtras.PlasmoidHeading.Footer
        visible: full.hiddenCount > 0 && !full.monitor.errorText
        RowLayout {
            anchors.fill: parent
            Kirigami.Icon {
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                source: "view-hidden"
                opacity: 0.7
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: full.hiddenText
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                opacity: 0.8
                elide: Text.ElideRight
            }
            PlasmaComponents.ToolButton {
                text: i18n("Show all")
                font: Kirigami.Theme.smallFont
                onClicked: full.setConfig("statusFilter", "all")
            }
        }
    }

    PlasmaComponents.ScrollView {
        anchors.fill: parent
        // Keep the list exactly as wide as the view; no horizontal overflow.
        contentWidth: availableWidth
        PlasmaComponents.ScrollBar.horizontal.policy: PlasmaComponents.ScrollBar.AlwaysOff

        contentItem: ListView {
            id: list
            clip: true
            model: full.shown
            spacing: Kirigami.Units.smallSpacing
            topMargin: Kirigami.Units.smallSpacing
            bottomMargin: Kirigami.Units.smallSpacing
            // Create every card, even off screen. Otherwise contentHeight is an estimate
            // that leaves out section headings, and the pinned height comes out short.
            cacheBuffer: 100000

            // Grouped by `group`, not `host`: a section named "" gets no heading.
            section.property: full.grouped ? "group" : ""
            section.delegate: ComputerHeading {
                required property string section
                width: ListView.view.width
                host: section === "local" ? "" : section.replace(/^ssh:/, "")
            }

            // Computers that could not be checked, each with its reason. The rest of
            // the list still shows.
            header: ColumnLayout {
                width: ListView.view.width
                spacing: 0
                visible: full.listedFailures.length > 0
                // The list keeps its place when its header grows, which would leave
                // a new problem out of sight above the first card.
                onHeightChanged: Qt.callLater(list.positionViewAtBeginning)
                height: visible ? implicitHeight : 0

                Repeater {
                    model: full.listedFailures
                    delegate: HostFailure {
                        required property string modelData
                        host: modelData
                    }
                }
            }

            delegate: PlasmaComponents.ItemDelegate {
                id: item
                required property var modelData
                readonly property bool isRunning: modelData.status === "running"
                readonly property bool isStopped: !isRunning && modelData.status !== ""
                readonly property string busyState: full.monitor.busy[modelData.key] || ""
                readonly property string actionError: full.monitor.actionErrors[modelData.key] || ""
                // On another computer: listed only, for now.
                readonly property bool isRemote: modelData.host !== ""
                property bool confirmingRemove: false

                width: ListView.view.width
                hoverEnabled: false
                down: false
                // A custom background drops the theme's frame margins, so pad explicitly.
                leftPadding: Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing
                rightPadding: Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: Kirigami.Units.largeSpacing

                // Each sandbox is a faint card, drawn from theme colours.
                background: Rectangle {
                    readonly property color ink: Kirigami.Theme.textColor
                    // Inset inside the delegate, so the list never gets wider than the view.
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing
                    anchors.rightMargin: Kirigami.Units.smallSpacing
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.rgba(ink.r, ink.g, ink.b, 0.035)
                    border.width: 1
                    border.color: Qt.rgba(ink.r, ink.g, ink.b, 0.07)
                }

                onBusyStateChanged: {
                    if (busyState)
                        confirmingRemove = false;
                }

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
                                    case "starting":
                                        return i18n("starting…");
                                    case "stopping":
                                        return i18n("stopping…");
                                    case "removing":
                                        return i18n("removing…");
                                    }
                                    return item.modelData.status;
                                }
                                textFormat: Text.PlainText
                                color: item.busyState ? Kirigami.Theme.highlightColor : item.isRunning ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor
                            }
                        }
                        Detail {
                            text: full.monitor.resourceText(item.modelData)
                        }
                        // Up to three ports as buttons; with more, the first three and a
                        // "More" button that lists them all.
                        Flow {
                            id: portsRow
                            readonly property var ports: item.modelData.ports
                            readonly property bool overflow: ports.length > 3
                            Layout.fillWidth: true
                            Layout.topMargin: Kirigami.Units.smallSpacing / 2
                            Layout.bottomMargin: Kirigami.Units.smallSpacing / 2
                            visible: ports.length > 0
                            spacing: Kirigami.Units.smallSpacing

                            PlasmaComponents.Label {
                                height: morePill.implicitHeight
                                verticalAlignment: Text.AlignVCenter
                                text: i18n("Ports")
                                textFormat: Text.PlainText
                                font: Kirigami.Theme.smallFont
                                opacity: 0.6
                            }
                            Repeater {
                                model: portsRow.overflow ? portsRow.ports.slice(0, 3) : portsRow.ports
                                delegate: PortPill {
                                    required property var modelData
                                    port: modelData
                                    sandboxName: item.modelData.name
                                    remote: item.isRemote
                                    remoteHost: item.modelData.host
                                    running: item.isRunning
                                }
                            }
                            PortPill {
                                id: morePill
                                visible: portsRow.overflow
                                isMore: true
                                open: portsPopup.opened
                                tip: i18n("Show all %1 ports", portsRow.ports.length)
                                onTriggered: portsPopup.open()

                                PortsPopup {
                                    id: portsPopup
                                    ports: portsRow.ports
                                    sandboxName: item.modelData.name
                                    remote: item.isRemote
                                    running: item.isRunning
                                }
                            }
                        }
                        Detail {
                            text: [item.modelData.agent, item.modelData.workspace].filter(Boolean).join(" · ")
                            elide: Text.ElideMiddle
                        }
                        // What the list is sorted by, e.g. "Last used 4 minutes ago".
                        Detail {
                            text: full.monitor.sortValueText(item.modelData)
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

                    // [Start | Stop]   ...   Code editor · Terminal · ⋯ (Remove)
                    RowLayout {
                        visible: !item.confirmingRemove
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        spacing: 0

                        LifecycleControl {
                            sandbox: item.modelData
                            running: item.isRunning
                            stopped: item.isStopped
                            busy: item.busyState !== ""
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        ActionButton {
                            iconSource: full.codeIcon
                            // `sbx setup ssh` on this computer only matters for its own sandboxes.
                            readonly property bool sshReady: item.isRemote || full.monitor.sshReady || !full.monitor.editorNeedsSsh
                            available: item.isRunning && !item.busyState && full.monitor.editorProgram !== "" && full.monitor.editorAvailable && sshReady
                            tip: full.monitor.editorProgram === "" && full.monitor.editorAuto ? i18n("No code editor found. Install VS Code, VSCodium, Cursor, Windsurf or Zed, or set a command in this widget's settings") : full.monitor.editorProgram === "" ? i18n("No code editor is set in this widget's settings") : !full.monitor.editorAvailable ? i18n("The code editor program \"%1\" was not found", full.monitor.editorProgram) : !sshReady ? i18n("SSH to sandboxes is not set up. Run: sbx setup ssh") : !item.isRunning ? i18n("Start %1 to open it in your code editor", item.modelData.name) : item.busyState ? "" : item.isRemote && full.monitor.editorHost(item.modelData) === item.modelData.host ? i18n("No SSH host for %1 found in ~/.ssh/config, so this opens its workspace folder on %2", item.modelData.name, item.modelData.host) : item.isRemote ? i18n("Open %1 in your code editor, through %2", item.modelData.name, full.monitor.editorHost(item.modelData)) : i18n("Open %1 in your code editor", item.modelData.name)
                            onTriggered: full.monitor.openInEditor(item.modelData)
                        }
                        ActionButton {
                            iconSource: full.terminalIcon
                            available: item.isRunning && !item.busyState
                            tip: !item.isRunning ? i18n("Start %1 to open a terminal in it", item.modelData.name) : item.busyState ? "" : item.isRemote ? i18n("Open a terminal in %1 on %2", item.modelData.name, item.modelData.host) : i18n("Open a terminal in %1", item.modelData.name)
                            onTriggered: full.monitor.openTerminal(item.modelData)
                        }
                        // Overflow menu: Remove now, more actions later.
                        ActionButton {
                            id: moreButton
                            iconName: "overflow-menu"
                            available: !item.busyState
                            tip: i18n("More actions")
                            onTriggered: moreMenu.openRelative()

                            PlasmaExtras.Menu {
                                id: moreMenu
                                visualParent: moreButton
                                PlasmaExtras.MenuItem {
                                    icon: "edit-delete"
                                    text: item.isRunning ? i18n("Remove… (stop it first)") : i18n("Remove…")
                                    enabled: item.isStopped && !item.busyState
                                    onClicked: item.confirmingRemove = true
                                }
                            }
                        }
                    }

                    RowLayout {
                        visible: item.confirmingRemove
                        Layout.topMargin: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: item.isRemote ? i18n("Remove %1 from %2? Its workspace files stay.", item.modelData.name, item.modelData.host) : i18n("Remove this sandbox? Your workspace files stay.")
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
                visible: list.count === 0 && !full.monitor.sbxMissing && !full.showLoginHelp
                iconName: full.monitor.errorText ? "dialog-warning" : full.hiddenCount > 0 ? "view-filter" : "folder-docker-symbolic"
                text: full.monitor.errorText ? full.monitor.summary : !full.monitor.loaded ? i18n("Checking…") : full.hiddenCount === 0 ? i18n("No sandboxes") : full.statusFilter === "running" ? i18n("No running sandboxes") : i18n("No stopped sandboxes")
                explanation: full.monitor.errorText || (full.hiddenCount > 0 ? full.hiddenText : "")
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
                    textFormat: Text.RichText
                    text: i18n("Install the %1 command line tool and sign in. If it is already installed, give its full path in this widget's settings (run %2 in a terminal to find it).", full.code("sbx"), full.code("type -p sbx"))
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

    // Commands styled like Markdown code: fixed-width font on a faint background blended
    // from the theme's own colours, with a hair space on the left only (the monospace
    // glyphs already leave a little room on the right). Rich text is needed for the
    // background; StyledText has no background support.
    function code(command) {
        const bg = Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.15);
        return "<span style=\"font-family: '" + Kirigami.Theme.fixedWidthFont.family + "', monospace; background-color: " + Qt.rgba(bg.r, bg.g, bg.b, 1) + ";\">&#8202;" + command + "</span>";
    }

    // A computer that could not be checked, with the reason. If it refused the login,
    // says why and offers the fix, with ssh's own message in the tooltip.
    component HostFailure: RowLayout {
        id: failure
        property string host
        readonly property string errorText: (full.monitor.hostStates[host] || {}).errorText || ""
        readonly property var problem: full.monitor.loginProblems[host] || null
        readonly property string reason: problem ? problem.state : ""
        readonly property string title: {
            switch (reason) {
            case "locked":
                return i18n("%1: SSH key locked", host);
            case "noAgent":
                return i18n("%1: no SSH agent running", host);
            case "agentOff":
                return i18n("%1: SSH agent turned off", host);
            case "noKey":
                return i18n("%1: no SSH key found", host);
            case "refused":
                return i18n("%1: SSH key refused", host);
            }
            return i18n("%1: %2", full.monitor.hostLabel(host), errorText);
        }
        readonly property string advice: {
            switch (reason) {
            case "locked":
                return i18n("Unlock it to see this computer's sandboxes. A terminal will ask for the key's passphrase.");
            case "noAgent":
                return i18n("Your key has a passphrase, and only an SSH agent can keep it unlocked. To start one, run:");
            case "agentOff":
                return i18n("Your key has a passphrase, but IdentityAgent in your SSH config stops this computer using the agent that would keep it unlocked.");
            case "noKey":
                return i18n("The widget logs in with an SSH key. If a password manager holds yours, unlock it.");
            case "refused":
                return i18n("This computer doesn't accept your key. To add it, if you can log in with a password, run:");
            }
            return "";
        }
        readonly property string command: reason === "noAgent" ? "systemctl --user enable --now ssh-agent.service" : reason === "refused" ? "ssh-copy-id " + host : ""

        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: problem ? Kirigami.Units.smallSpacing : 0

        Kirigami.Icon {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            source: failure.reason === "locked" ? "object-locked-symbolic" : "dialog-warning"
        }
        ColumnLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: failure.title
                textFormat: Text.PlainText
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.bold: failure.problem !== null
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                HoverHandler {
                    id: titleHover
                }
                PlasmaComponents.ToolTip {
                    text: failure.errorText
                    visible: titleHover.hovered && failure.problem !== null
                }
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: failure.advice
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                opacity: 0.8
                wrapMode: Text.Wrap
            }
            // Only a fixed command or a checked host name, so safe as rich text.
            PlasmaComponents.Label {
                Layout.fillWidth: true
                visible: failure.command !== ""
                text: full.code(failure.command)
                textFormat: Text.RichText
                font: Kirigami.Theme.smallFont
                wrapMode: Text.Wrap
            }
            RowLayout {
                visible: failure.problem !== null
                SetupButton {
                    id: unlockButton
                    visible: failure.reason === "locked"
                    icon.name: "object-unlocked"
                    text: i18n("Unlock…")
                    onClicked: full.monitor.unlockKeys(failure.host)
                    PlasmaComponents.ToolTip {
                        text: i18n("Runs in a terminal: %1", "ssh-add " + (failure.problem ? failure.problem.keys.join(" ") : ""))
                        visible: unlockButton.hovered
                    }
                }
                SetupButton {
                    visible: failure.command !== ""
                    icon.name: "edit-copy"
                    text: copiedTimer.running ? i18n("Copied") : i18n("Copy command")
                    onClicked: {
                        clipboard.text = failure.command;
                        clipboard.selectAll();
                        clipboard.copy();
                        copiedTimer.restart();
                    }
                    Timer {
                        id: copiedTimer
                        interval: 2000
                    }
                }
                SetupButton {
                    icon.name: "help-contents"
                    text: failure.reason === "locked" ? i18n("Unlock at login") : i18n("Help")
                    onClicked: Qt.openUrlExternally(full.monitor.sshHelpUrl + "#" + ({
                            locked: "unlock-your-key-at-login",
                            noAgent: "no-ssh-agent-running",
                            agentOff: "ssh-agent-turned-off",
                            noKey: "no-ssh-key-found",
                            refused: "ssh-key-refused"
                        })[failure.reason])
                }
            }
        }
    }

    // QML has no clipboard of its own; a text field can copy its selection.
    TextEdit {
        id: clipboard
        visible: false
    }

    component Detail: PlasmaComponents.Label {
        Layout.fillWidth: true
        visible: text !== ""
        textFormat: Text.PlainText
        font: Kirigami.Theme.smallFont
        opacity: 0.8
        elide: Text.ElideRight
    }

    // A published port as a small flat button: faint neutral fill and outline, the
    // host port, the sandbox port when it differs, and ↗. Ports that can't be opened
    // (sandbox stopped, or UDP) have no fill and a dashed outline. Also used, with
    // isMore, for the "More" button.
    component PortPill: Item {
        id: pill
        property var port: ({})
        property string sandboxName
        property string remoteHost
        property bool running
        property bool isMore: false
        property bool open: false
        property bool remote: false
        property string tip: pill.remote ? i18n("Port %1 on %2. Opening ports on other computers is not available yet.", pill.port.host, pill.remoteHost) : !pill.port.url ? i18n("UDP port %1 can't be opened in a browser", pill.port.host) : !pill.running ? i18n("Start %1 to open this port", pill.sandboxName) : pill.port.sandbox !== pill.port.host ? i18n("Open %1\nPort %2 inside the sandbox", pill.port.url, pill.port.sandbox) : i18n("Open %1", pill.port.url)
        readonly property bool available: isMore || (running && !!port.url)
        readonly property color ink: Kirigami.Theme.textColor
        readonly property bool lit: available && (hover.hovered || activeFocus || open)
        signal triggered

        implicitWidth: content.implicitWidth + Kirigami.Units.largeSpacing * 1.5
        implicitHeight: content.implicitHeight + Kirigami.Units.smallSpacing
        activeFocusOnTab: available
        Keys.onReturnPressed: pill.activate()
        Keys.onSpacePressed: pill.activate()

        function activate() {
            if (!available) {
                return;
            }
            if (isMore) {
                triggered();
            } else {
                Qt.openUrlExternally(port.url);
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: pill.available
            radius: height / 2
            color: Qt.rgba(pill.ink.r, pill.ink.g, pill.ink.b, mouse.pressed ? 0.22 : pill.lit ? 0.15 : 0.07)
            border.width: 1
            border.color: Qt.rgba(pill.ink.r, pill.ink.g, pill.ink.b, pill.lit ? 0.38 : 0.22)
        }
        // Dashed stadium outline, drawn from lines and arcs.
        Shape {
            anchors.fill: parent
            visible: !pill.available
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                readonly property real r: pill.height / 2 - 0.5
                strokeColor: Qt.rgba(pill.ink.r, pill.ink.g, pill.ink.b, 0.2)
                strokeWidth: 1
                strokeStyle: ShapePath.DashLine
                dashPattern: [3, 2]
                fillColor: "transparent"
                startX: r + 0.5
                startY: 0.5
                PathLine {
                    x: pill.width - pill.height / 2
                    y: 0.5
                }
                PathArc {
                    x: pill.width - pill.height / 2
                    y: pill.height - 0.5
                    radiusX: pill.height / 2 - 0.5
                    radiusY: radiusX
                }
                PathLine {
                    x: pill.height / 2
                    y: pill.height - 0.5
                }
                PathArc {
                    x: pill.height / 2
                    y: 0.5
                    radiusX: pill.height / 2 - 0.5
                    radiusY: radiusX
                }
            }
        }
        RowLayout {
            id: content
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing / 2
            opacity: pill.available ? 1 : 0.55

            PlasmaComponents.Label {
                text: pill.isMore ? i18n("More") : pill.port.host
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
            }
            PlasmaComponents.Label {
                visible: !pill.isMore && pill.port.sandbox !== pill.port.host
                text: "→" + pill.port.sandbox
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                opacity: 0.6
            }
            PlasmaComponents.Label {
                visible: !pill.isMore && !String(pill.port.protocol).startsWith("tcp")
                text: i18n("UDP")
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                opacity: 0.6
            }
            PlasmaComponents.Label {
                visible: pill.available
                text: pill.isMore ? "▾" : "↗"
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                opacity: pill.lit ? 1 : 0.6
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            enabled: pill.available
            // Set on both: an enabled MouseArea's cursor wins over the HoverHandler's,
            // and a disabled one still shows its cursor.
            cursorShape: pill.available ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: pill.activate()
        }
        HoverHandler {
            id: hover
            cursorShape: pill.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        }
        PlasmaComponents.ToolTip {
            text: pill.tip
            visible: hover.hovered && !pill.open && pill.tip !== ""
        }
    }

    // Every published port of one sandbox, as a short list that scrolls.
    component PortsPopup: PlasmaComponents.Popup {
        id: portsPopup
        property var ports: []
        property string sandboxName
        property bool running
        property bool remote: false

        y: parent.height + Kirigami.Units.smallSpacing
        // Kept inside the popup window, sliding up or left if needed.
        margins: Kirigami.Units.smallSpacing
        width: Kirigami.Units.gridUnit * 13
        height: Math.min(portList.contentHeight, Kirigami.Units.gridUnit * 10) + topPadding + bottomPadding
        padding: Kirigami.Units.smallSpacing
        // Opaque: the theme's popup frame is translucent and, inside the widget's own
        // window, has no blur behind it, so the cards showed through.
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.inherit: false
        background: Rectangle {
            readonly property color ink: Kirigami.Theme.textColor
            color: Kirigami.Theme.backgroundColor
            radius: Kirigami.Units.cornerRadius
            border.width: 1
            border.color: Qt.rgba(ink.r, ink.g, ink.b, 0.25)
        }
        function openPort(index) {
            const port = ports[index];
            if (running && port && port.url) {
                Qt.openUrlExternally(port.url);
                close();
            }
        }
        onOpened: {
            portList.currentIndex = -1;
            portList.forceActiveFocus();
        }

        contentItem: ListView {
            id: portList
            clip: true
            model: portsPopup.ports
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: true
            highlightFollowsCurrentItem: false
            PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {}
            Keys.onReturnPressed: portsPopup.openPort(currentIndex)
            Keys.onEnterPressed: portsPopup.openPort(currentIndex)

            header: PlasmaComponents.Label {
                width: ListView.view.width
                leftPadding: Kirigami.Units.smallSpacing * 2
                bottomPadding: Kirigami.Units.smallSpacing
                text: portsPopup.remote ? i18n("Opening ports on other computers is not available yet") : portsPopup.running ? i18np("%1 published port · click to open", "%1 published ports · click to open", portsPopup.ports.length) : i18n("Start %1 to open its ports", portsPopup.sandboxName)
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                opacity: 0.85
                elide: Text.ElideRight
            }
            delegate: PlasmaComponents.ItemDelegate {
                id: portRow
                required property var modelData
                required property int index
                width: ListView.view.width
                enabled: portsPopup.running && !!modelData.url
                highlighted: ListView.isCurrentItem
                onClicked: portsPopup.openPort(index)
                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    PlasmaComponents.Label {
                        Layout.minimumWidth: Kirigami.Units.gridUnit * 2.5
                        text: portRow.modelData.host
                        textFormat: Text.PlainText
                        font.bold: portRow.enabled
                    }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: !String(portRow.modelData.protocol).startsWith("tcp") ? i18n("UDP") : portRow.modelData.sandbox !== portRow.modelData.host ? i18n("→ sandbox %1", portRow.modelData.sandbox) : ""
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        opacity: 0.8
                        elide: Text.ElideRight
                    }
                    PlasmaComponents.Label {
                        visible: portRow.enabled
                        text: i18n("↗ Open")
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        opacity: portRow.hovered || portRow.highlighted ? 1 : 0.8
                    }
                }
            }
        }
    }

    // Bundled so they look the same whatever the icon theme draws.
    readonly property url terminalIcon: Qt.resolvedUrl("../icons/terminal-symbolic.svg")
    readonly property url codeIcon: Qt.resolvedUrl("../icons/code-symbolic.svg")

    // A computer's heading in the list, styled like PlasmaExtras.ListSectionHeader,
    // with an icon for this computer or a remote one, and a terminal button for remotes.
    component ComputerHeading: PlasmaComponents.ItemDelegate {
        id: heading
        property string host

        hoverEnabled: false
        activeFocusOnTab: false
        background: null
        topPadding: Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing

        contentItem: RowLayout {
            id: headingRow
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                opacity: 0.75
                source: heading.host ? "network-server-symbolic" : "computer-symbolic"
            }
            Kirigami.Heading {
                Layout.maximumWidth: headingRow.width
                Layout.alignment: Qt.AlignVCenter
                opacity: 0.75
                level: 5
                type: Kirigami.Heading.Primary
                font.weight: Font.Bold
                text: full.monitor.hostLabel(heading.host)
                elide: Text.ElideRight
            }
            KSvg.SvgItem {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Kirigami.Units.smallSpacing
                imagePath: "widgets/line"
                elementId: "horizontal-line"
            }
            ActionButton {
                visible: heading.host !== ""
                iconSource: full.terminalIcon
                tip: i18n("Open a terminal on %1", heading.host)
                onTriggered: full.monitor.openHostTerminal(heading.host)
            }
        }
    }

    // A flat icon button. The tooltip sits on a wrapper so it also shows while the
    // button is disabled, explaining why. Danger buttons turn red on hover.
    component ActionButton: Item {
        id: actionButton
        property string iconName
        property url iconSource
        property string tip
        property bool danger: false
        // Not `enabled`: disabling this wrapper would also disable the tooltip's hover.
        property bool available: true
        signal triggered

        implicitWidth: button.implicitWidth
        implicitHeight: button.implicitHeight

        PlasmaComponents.ToolButton {
            id: button
            anchors.fill: parent
            enabled: actionButton.available
            icon.name: actionButton.iconName
            icon.source: actionButton.iconSource
            icon.color: actionButton.danger && hovered ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            display: PlasmaComponents.AbstractButton.IconOnly
            text: actionButton.tip
            onClicked: actionButton.triggered()
        }
        HoverHandler {
            id: hover
        }
        PlasmaComponents.ToolTip {
            text: actionButton.tip
            visible: hover.hovered && actionButton.tip !== ""
        }
    }

    // Start | Stop as one joined control with rounded outer ends. The segment for the
    // current state is filled (green while running, faint grey while stopped); the
    // other segment is the action, tinted with the highlight colour on hover.
    component LifecycleControl: Item {
        id: lifecycle
        property var sandbox
        property bool running
        property bool stopped
        property bool busy
        readonly property int segmentWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.largeSpacing * 2
        readonly property color ink: Kirigami.Theme.textColor

        implicitWidth: segmentWidth * 2
        implicitHeight: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 3

        Row {
            anchors.fill: parent
            LifecycleSegment {
                control: lifecycle
                first: true
                iconName: "media-playback-start"
                current: lifecycle.running
                currentColor: Kirigami.Theme.positiveTextColor
                available: lifecycle.stopped && !lifecycle.busy
                tip: lifecycle.running ? i18n("%1 is running", lifecycle.sandbox.name) : available ? i18n("Start %1", lifecycle.sandbox.name) : ""
                onTriggered: full.monitor.startSandbox(lifecycle.sandbox)
            }
            LifecycleSegment {
                control: lifecycle
                iconName: "media-playback-stop"
                current: lifecycle.stopped
                // Stopped reads as "pressed in": a darker, sunken fill (the same black
                // shade as the panel strip), so it doesn't look like a raised button.
                currentColor: Qt.rgba(0, 0, 0, 1)
                available: lifecycle.running && !lifecycle.busy
                tip: lifecycle.stopped ? i18n("%1 is stopped", lifecycle.sandbox.name) : available ? i18n("Stop %1", lifecycle.sandbox.name) : ""
                onTriggered: full.monitor.stopSandbox(lifecycle.sandbox)
            }
        }
        // Outline and divider drawn on top of the segment fills.
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(lifecycle.ink.r, lifecycle.ink.g, lifecycle.ink.b, 0.25)
        }
        Rectangle {
            x: lifecycle.segmentWidth
            width: 1
            height: parent.height
            color: Qt.rgba(lifecycle.ink.r, lifecycle.ink.g, lifecycle.ink.b, 0.25)
        }
    }

    component LifecycleSegment: Item {
        id: segment
        required property LifecycleControl control
        property bool first: false
        property string iconName
        property bool current
        property color currentColor
        property bool available
        property string tip
        signal triggered

        width: control.segmentWidth
        height: control.height

        readonly property color fill: current ? Qt.rgba(currentColor.r, currentColor.g, currentColor.b, segment.first ? 0.16 : 0.3) : hover.hovered && available ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, mouse.pressed ? 0.35 : 0.2) : "transparent"

        // Rounded on the outer end only: a pill twice the segment's width, clipped to
        // its outer half. One shape, so the translucent fill never overlaps itself.
        Item {
            anchors.fill: parent
            clip: true
            Rectangle {
                x: segment.first ? 0 : -parent.width
                width: parent.width * 2
                height: parent.height
                radius: height / 2
                color: segment.fill
            }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.small
            height: width
            source: segment.iconName
            isMask: true
            color: segment.current && segment.first ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor
            opacity: segment.current || segment.available ? 1 : 0.35
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            enabled: segment.available
            onClicked: segment.triggered()
        }
        HoverHandler {
            id: hover
        }
        PlasmaComponents.ToolTip {
            text: segment.tip
            visible: hover.hovered && segment.tip !== ""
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
            color: setupButton.down ? Qt.rgba(accent.r, accent.g, accent.b, 0.35) : setupButton.hovered ? Qt.rgba(accent.r, accent.g, accent.b, 0.2) : Qt.rgba(text.r, text.g, text.b, 0.08)
            border.width: 1
            border.color: setupButton.hovered || setupButton.visualFocus ? accent : Qt.rgba(text.r, text.g, text.b, 0.3)
        }
    }
}

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as Plasma5Support

KCM.SimpleKCM {
    id: page

    property int cfg_panelStyle
    property string cfg_iconDesign
    property string cfg_iconColours
    property alias cfg_stripCustomColor: stripCustomColor.checked
    property alias cfg_stripColor: stripColor.color
    property alias cfg_hideWhenIdle: hideWhenIdle.checked
    property string cfg_stripCounts
    property var cfg_stripHosts: []
    property alias cfg_pollSeconds: pollSeconds.value
    property alias cfg_remotePollSeconds: remotePollSeconds.value
    property alias cfg_showResources: showResources.checked
    property alias cfg_sbxPath: sbxPath.text
    property alias cfg_terminalCommand: terminalCommand.text
    property alias cfg_editorCommand: editorCommand.text
    property alias cfg_showLocal: showLocal.checked
    property var cfg_remoteHosts: []
    property var cfg_addedHosts: []
    property alias cfg_remoteSbxPath: remoteSbxPath.text
    property alias cfg_reuseSshConnections: reuseSsh.checked
    // Sort and filter are chosen from the popup's header, not on this page.
    property string cfg_sortOrder
    property bool cfg_runningFirst
    property string cfg_statusFilter

    // A small outlined word, such as "jump host", with a tooltip explaining it.
    component Tag: Rectangle {
        id: tag
        property alias text: tagLabel.text
        property string tip
        readonly property color ink: Kirigami.Theme.textColor
        implicitWidth: tagLabel.implicitWidth + Kirigami.Units.largeSpacing
        implicitHeight: tagLabel.implicitHeight + Kirigami.Units.smallSpacing / 2
        radius: height / 2
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(ink.r, ink.g, ink.b, 0.3)
        QQC2.Label {
            id: tagLabel
            anchors.centerIn: parent
            textFormat: Text.PlainText
            font: Kirigami.Theme.smallFont
            opacity: 0.8
        }
        HoverHandler {
            id: tagHover
        }
        QQC2.ToolTip.text: tip
        QQC2.ToolTip.visible: tagHover.hovered && tip !== ""
    }

    // Small explanatory text shown under a setting.
    component Hint: QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 20
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
        opacity: 0.8
    }

    // A panel style to pick: a preview of it on a mock panel, with a radio
    // button underneath. Clicking either selects it.
    component StyleChoice: ColumnLayout {
        id: choice

        required property int styleIndex
        property alias text: radio.text
        default property alias preview: mockPanel.data
        readonly property bool selected: page.cfg_panelStyle === styleIndex

        spacing: Kirigami.Units.smallSpacing

        // Uses the panel's colour set, so the preview follows the colour scheme.
        Rectangle {
            id: mockPanel
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Kirigami.Units.gridUnit * 7
            implicitHeight: Kirigami.Units.gridUnit * 2
            radius: Kirigami.Units.smallSpacing
            Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
            Kirigami.Theme.inherit: false
            color: Kirigami.Theme.backgroundColor
            border.width: choice.selected ? 2 : 1
            border.color: choice.selected ? page.highlightColour : page.outlineColour
            Accessible.ignored: true

            TapHandler {
                onTapped: page.cfg_panelStyle = choice.styleIndex
            }
        }
        // Not checkable: the binding below keeps it in step with the setting.
        QQC2.RadioButton {
            id: radio
            Layout.alignment: Qt.AlignHCenter
            checkable: false
            checked: choice.selected
            onClicked: page.cfg_panelStyle = choice.styleIndex
        }
    }

    // Code editors that can open a folder over SSH from the command line.
    // Picking one fills in the command, which can then be edited.
    readonly property var editorPresets: [
        {
            text: "VS Code",
            command: "code --remote ssh-remote+{host} {path}"
        },
        {
            text: "VSCodium",
            command: "codium --remote ssh-remote+{host} {path}"
        },
        {
            text: "Cursor",
            command: "cursor --remote ssh-remote+{host} {path}"
        },
        {
            text: "Windsurf",
            command: "windsurf --remote ssh-remote+{host} {path}"
        },
        {
            text: "Zed",
            command: "zed ssh://{host}{path}"
        },
        {
            text: i18n("Custom"),
            command: ""
        }
    ]
    // True once "Custom" is picked, so it stays selected even if the command
    // still matches an editor in the list.
    property bool customEditorChosen: false

    // Selects the editor whose command matches the text field, or Custom.
    function syncEditorChoice() {
        const custom = editorPresets.length - 1;
        const match = editorPresets.findIndex((preset, index) => index < custom && preset.command === editorCommand.text.trim());
        editorChoice.currentIndex = customEditorChosen || match < 0 ? custom : match;
    }

    // Computers' host aliases from ~/.ssh/config, once looked for; null until then.
    // Entries that reach a sandbox are left out.
    property var foundHosts: null
    readonly property var offeredHosts: {
        const all = [];
        for (const host of cfg_remoteHosts.concat(cfg_addedHosts, foundHosts || [])) {
            if (!all.includes(host)) {
                all.push(host);
            }
        }
        return all;
    }

    // Lists every plain Host alias in ~/.ssh/config and the files it includes,
    // with what `ssh -G` says it resolves to. That only reads the config: nothing
    // is connected to, and known_hosts is not read.
    function findHosts(show) {
        hostFinder.show = hostFinder.show || show;
        const script = 'cd "$HOME/.ssh" 2>/dev/null || exit 0; set -- config; ' + 'for p in $(awk \'tolower($1)=="include"{for(i=2;i<=NF;i++)print $i}\' config 2>/dev/null); do ' + 'p=${p#\\"}; p=${p%\\"}; case $p in "~/"*) p="$HOME/${p#??}";; esac; ' + 'for f in $p; do [ -f "$f" ] && set -- "$@" "$f"; done; done; ' + 'for a in $(awk \'tolower($1)=="host"{for(i=2;i<=NF;i++)print $i}\' "$@" 2>/dev/null | grep -E \'^[A-Za-z0-9_][A-Za-z0-9._@:-]*$\' | sort -u); do ' + 'ssh -G -- "$a" 2>/dev/null | awk -v a="$a" \'{k=tolower($1)} k=="hostname"||k=="proxyjump"||k=="proxycommand"{$1=""; print a "\\t" k "\\t" substr($0,2)}\'; done';
        hostFinder.connectSource("sh -c " + "'" + script.replace(/'/g, "'\\''") + "'");
    }

    // Notes on found hosts, by name, such as what a host goes through.
    property var hostNotes: ({})
    // SSH config entries that reach a sandbox: [{ alias, via, target }], where via is
    // the computer they go through and target the sandbox's NAME.sbx.
    property var sandboxEntries: []

    function sameComputer(a, b) {
        const address = name => (hostFinder.hostnames[name] || name).replace(/^.*@/, "");
        return a === b || address(a) === address(b);
    }

    // Small tags beside a host: what it is reached through, and whether other
    // hosts jump through it. Each has a tooltip saying what it means.
    function hostTags(host) {
        const notes = hostNotes[host] || {};
        const tags = [];
        if (notes.via) {
            tags.push({
                text: i18n("via %1", notes.via),
                tip: i18n("Reached through %1, as set in your SSH config", notes.via)
            });
        }
        if ((notes.jumpFor || []).length > 0) {
            tags.push({
                text: i18n("jump host"),
                tip: i18n("%1 connects through this host. It only needs ticking if it runs sandboxes itself.", notes.jumpFor.join(", "))
            });
        }
        return tags;
    }

    // The rows under a host: each sandbox on it, and each SSH config entry that
    // reaches a sandbox through it. [{ name, entry, tag, tip, warn, dim }].
    function hostChildren(host) {
        const check = hostChecks[host] || {};
        const entries = sandboxEntries.filter(entry => sameComputer(entry.via, host));
        const tagOf = entry => entry.kind === "proxy" ? i18n("sbx proxy") : i18n("jump");
        const routeOf = entry => entry.kind === "proxy" ? i18n("Your SSH host %1 runs \"sbx ssh proxy %2\" on %3. The code editor opens the sandbox through it.", entry.alias, entry.target, host) : i18n("Your SSH host %1 jumps through %3 to %2. The code editor opens the sandbox through it.", entry.alias, entry.target, host);
        const rows = [];
        for (const name of check.names || []) {
            const entry = entries.find(e => e.target === name + ".sbx");
            rows.push(entry ? {
                name: name,
                entry: entry.alias,
                tag: tagOf(entry),
                tip: routeOf(entry)
            } : {
                name: name,
                entry: "",
                tag: i18n("folder"),
                tip: i18n("No SSH host in your config reaches this sandbox, so the code editor opens its workspace folder on %1.", host),
                dim: true
            });
        }
        for (const entry of entries) {
            const found = (check.names || []).some(name => entry.target === name + ".sbx");
            if (!found) {
                rows.push({
                    name: entry.target.replace(/\.sbx$/, ""),
                    entry: entry.alias,
                    tag: tagOf(entry),
                    tip: check.state === "ok" ? i18n("Your SSH host %1 points to sandbox %2, which %3 doesn't have.", entry.alias, entry.target, host) : routeOf(entry),
                    warn: check.state === "ok"
                });
            }
        }
        return rows;
    }

    // Test results per host: { state: "checking" | "ok" | "error", text }.
    property var hostChecks: ({})
    Component.onCompleted: {
        cfg_remoteHosts.forEach(host => checkHost(host));
        // Reads the SSH config only, to explain how each host's sandboxes are reached.
        findHosts(false);
    }

    // label is a word or two for the list; text the full message for its tooltip.
    function setCheck(host, state, label, text, names, missing) {
        const copy = Object.assign({}, hostChecks);
        copy[host] = {
            state: state,
            label: label,
            text: text,
            names: names || [],
            missing: !!missing
        };
        hostChecks = copy;
    }

    // Runs the same listing the widget runs, so a tick means the widget will work.
    function checkHost(host) {
        if (!/^[A-Za-z0-9_][A-Za-z0-9._@:-]*$/.test(host)) {
            setCheck(host, "error", i18n("Invalid name"), i18n("Not a valid SSH host name"));
            return;
        }
        const quote = text => "'" + String(text).replace(/'/g, "'\\''") + "'";
        const remotePath = 'PATH="$PATH:$HOME/.local/bin:/usr/local/bin:/home/linuxbrew/.linuxbrew/bin:/usr/lib/docker-sbx/bin" ';
        const remote = "sh -c " + quote(remotePath + quote(remoteSbxPath.text.trim() || "sbx") + " ls --json");
        // A marker keeps two tests of the same host from being merged into one.
        const command = "timeout 15 ssh -T -o BatchMode=yes -o ConnectTimeout=5 -- " + quote(host) + " " + quote(remote) + " # " + Date.now();
        hostTester.hosts[command] = host;
        setCheck(host, "checking", "", "");
        hostTester.connectSource(command);
    }

    Plasma5Support.DataSource {
        id: hostTester
        engine: "executable"
        property var hosts: ({})
        onNewData: (source, data) => {
            disconnectSource(source);
            const host = hosts[source];
            delete hosts[source];
            const code = data["exit code"];
            const lastError = String(data["stderr"] || "").trim().split("\n").pop();
            let list = null;
            try {
                list = JSON.parse(String(data["stdout"] || "").trim() || "[]");
            } catch (e) {}
            if (code === 0 && Array.isArray(list)) {
                page.setCheck(host, "ok", i18np("%1 sandbox", "%1 sandboxes", list.length), i18n("Connected and listed its sandboxes with sbx"), list.filter(s => s && s.name).map(s => String(s.name)));
            } else if (code === 124) {
                page.setCheck(host, "error", i18n("Timed out"), i18n("No answer within 15 seconds"));
            } else if (code === 126 || code === 127) {
                page.setCheck(host, "error", i18n("No sbx"), i18n("Connected, but sbx was not found there"), [], true);
            } else {
                page.setCheck(host, "error", code === 255 ? i18n("Can't connect") : i18n("Failed"), lastError || i18n("Exit code %1", code));
            }
        }
    }

    Plasma5Support.DataSource {
        id: hostFinder
        engine: "executable"
        // Whether to offer the hosts found, or only learn their details.
        property bool show: false
        property var hostnames: ({})
        onNewData: (source, data) => {
            disconnectSource(source);
            const entries = {};
            for (const line of String(data["stdout"] || "").split("\n")) {
                const [alias, key, value] = line.split("\t");
                if (alias && key) {
                    entries[alias] = Object.assign(entries[alias] || {
                        alias: alias
                    }, {
                        [key]: value || ""
                    });
                }
            }
            const all = Object.values(entries);
            const words = text => String(text || "").split(/[\s"']+/).map(word => word.replace(/^.*@/, ""));
            const jumps = entry => String(entry.proxyjump || "").split(",").filter(Boolean).map(jump => jump.replace(/^.*@/, "").replace(/:\d+$/, ""));
            // An entry that reaches a sandbox rather than a computer: sbx's proxy run
            // over ssh, or a jump to a NAME.sbx host. Returns the computer it goes through.
            const sandboxVia = entry => {
                const proxy = words(entry.proxycommand);
                if (proxy.includes("proxy") && proxy.some(word => /\.sbx$/.test(word))) {
                    return proxy.find(word => entries[word] && word !== entry.alias) || "?";
                }
                return /\.sbx$/.test(entry.hostname || "") && jumps(entry).length > 0 ? jumps(entry)[0] : "";
            };
            const sandboxes = {};
            const computers = [];
            for (const entry of all) {
                const via = sandboxVia(entry);
                if (via) {
                    sandboxes[via] = (sandboxes[via] || []).concat([entry.alias]);
                } else if (!/\.sbx$/.test(entry.alias)) {
                    computers.push(entry);
                }
            }
            const names = {};
            for (const entry of all) {
                names[entry.alias] = entry.hostname || entry.alias;
            }
            hostFinder.hostnames = names;
            page.sandboxEntries = all.filter(entry => sandboxVia(entry)).map(entry => ({
                        alias: entry.alias,
                        via: sandboxVia(entry),
                        target: words(entry.proxycommand).find(word => /\.sbx$/.test(word)) || entry.hostname,
                        kind: words(entry.proxycommand).includes("proxy") ? "proxy" : "jump"
                    }));
            // Per computer: what it is reached through, and which computers jump through it.
            const notes = {};
            for (const entry of computers) {
                notes[entry.alias] = {
                    via: jumps(entry).length > 0 ? jumps(entry).join(", ") : entry.proxycommand ? i18n("a proxy command") : "",
                    jumpFor: computers.filter(other => jumps(other).includes(entry.alias)).map(other => other.alias)
                };
            }
            page.hostNotes = notes;
            if (!hostFinder.show) {
                return;
            }
            // Computers that sandbox entries go through first, as the likeliest to run
            // sandboxes, and jump hosts last.
            const rank = alias => sandboxes[alias] ? 0 : notes[alias].jumpFor.length > 0 ? 2 : 1;
            page.foundHosts = computers.map(entry => entry.alias).sort((a, b) => rank(a) - rank(b) || a.localeCompare(b));
        }
    }

    // The settings page's own colours, for the preview outlines.
    readonly property color highlightColour: Kirigami.Theme.highlightColor
    readonly property color outlineColour: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.2)

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Panel appearance")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Panel shows:")
            spacing: Kirigami.Units.largeSpacing * 2

            StyleChoice {
                styleIndex: 0
                text: i18n("Icon with running count")

                RowLayout {
                    anchors.centerIn: parent
                    spacing: Kirigami.Units.smallSpacing
                    // Kirigami.Theme here is the mock panel's colour set, so
                    // "to suit the panel" previews correctly.
                    PanelIcon {
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        design: page.cfg_iconDesign
                        colours: page.cfg_iconColours
                    }
                    PlasmaComponents.Label {
                        text: "2"
                        textFormat: Text.PlainText
                        font.bold: true
                    }
                }
            }
            StyleChoice {
                styleIndex: 1
                text: i18n("Text strip")

                StripPill {
                    anchors.centerIn: parent
                    value: "2"
                    // Kirigami.Theme here is the mock panel's colour set.
                    valueColor: stripCustomColor.checked ? stripColor.color : Kirigami.Theme.positiveTextColor
                }
            }
        }
        Hint {
            text: i18n("How the widget looks in the panel, here with two sandboxes running. Vertical panels always show the icon.")
        }
        QQC2.ComboBox {
            id: stripCounts
            Kirigami.FormData.label: i18n("Strip counts:")
            visible: page.cfg_panelStyle === 1 && page.cfg_remoteHosts.length > 0
            textRole: "text"
            valueRole: "value"
            model: [
                {
                    value: "total",
                    text: i18n("All computers together")
                },
                {
                    value: "remote",
                    text: i18n("This computer, and other computers together")
                },
                {
                    value: "each",
                    text: i18n("Each computer")
                },
                {
                    value: "chosen",
                    text: i18n("This computer, and the ones ticked below")
                }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_stripCounts))
            onActivated: page.cfg_stripCounts = currentValue
        }
        ColumnLayout {
            visible: stripCounts.visible && page.cfg_stripCounts === "chosen"
            Repeater {
                model: page.cfg_remoteHosts
                delegate: QQC2.CheckBox {
                    required property string modelData
                    text: modelData
                    checked: page.cfg_stripHosts.includes(modelData)
                    onToggled: page.cfg_stripHosts = checked ? page.cfg_stripHosts.concat([modelData]) : page.cfg_stripHosts.filter(h => h !== modelData)
                }
            }
        }
        // Example of the chosen counts, on a mock panel like the previews above.
        Rectangle {
            visible: stripCounts.visible && page.cfg_stripCounts !== "total"
            implicitWidth: countsPreview.implicitWidth + Kirigami.Units.largeSpacing * 2
            implicitHeight: Kirigami.Units.gridUnit * 2
            radius: Kirigami.Units.smallSpacing
            Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
            Kirigami.Theme.inherit: false
            color: Kirigami.Theme.backgroundColor
            Accessible.ignored: true

            StripPill {
                id: countsPreview
                readonly property color running: stripCustomColor.checked ? stripColor.color : Kirigami.Theme.positiveTextColor
                readonly property var names: (page.cfg_stripCounts === "chosen" ? page.cfg_remoteHosts.filter(h => page.cfg_stripHosts.includes(h)) : page.cfg_remoteHosts).map(h => h.replace(/^.*@/, "")).map(h => /^[0-9.]+$/.test(h) || h.includes(":") ? h : h.replace(/\..*$/, ""))
                anchors.centerIn: parent
                value: "1"
                valueColor: running
                extras: page.cfg_stripCounts === "remote" ? [
                    {
                        label: i18nc("Panel strip label for sandboxes on other computers", "SSH"),
                        value: "2",
                        valueColor: running
                    }
                ] : names.map((name, index) => ({
                            label: name,
                            value: String(index === 0 ? 2 : 0),
                            valueColor: index === 0 ? running : Kirigami.Theme.disabledTextColor
                        }))
            }
        }
        QQC2.ComboBox {
            id: iconDesign
            Kirigami.FormData.label: i18n("Icon:")
            textRole: "text"
            valueRole: "value"
            model: [
                {
                    value: "sandbox",
                    text: i18n("Whale in a sandbox")
                },
                {
                    value: "pulse",
                    text: i18n("Whale with a pulse")
                },
                {
                    value: "theme",
                    text: i18n("Docker folder from your icon theme")
                }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_iconDesign))
            onActivated: page.cfg_iconDesign = currentValue
        }
        QQC2.ComboBox {
            id: iconColours
            Kirigami.FormData.label: i18n("Icon colours:")
            // The icon theme's own icon comes in one style only.
            enabled: page.cfg_iconDesign !== "theme"
            textRole: "text"
            valueRole: "value"
            model: [
                {
                    value: "auto",
                    text: i18n("Full colour, light or dark to suit the panel")
                },
                {
                    value: "light",
                    text: i18n("Full colour, light")
                },
                {
                    value: "dark",
                    text: i18n("Full colour, dark")
                },
                {
                    value: "theme",
                    text: i18n("Colours from your colour scheme")
                },
                {
                    value: "monochrome",
                    text: i18n("Monochrome, like other panel icons")
                }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_iconColours))
            onActivated: page.cfg_iconColours = currentValue
        }
        Hint {
            text: i18n("Used by the icon style and on vertical panels. Full colour keeps the icon's own colours; \"to suit the panel\" uses the dark version on a dark panel. Colour scheme uses your accent, background and positive colours. The icon theme's Docker folder has no colour choices.")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Count colour:")
            visible: page.cfg_panelStyle === 1
            QQC2.CheckBox {
                id: stripCustomColor
                text: i18n("Use a custom colour")
            }
            KQuickControls.ColorButton {
                id: stripColor
                enabled: stripCustomColor.checked
                dialogTitle: i18n("Running count colour")
            }
        }
        Hint {
            visible: page.cfg_panelStyle === 1
            text: i18n("Otherwise the count uses your colour scheme's positive colour while sandboxes are running.")
        }
        QQC2.CheckBox {
            id: hideWhenIdle
            Kirigami.FormData.label: i18n("When idle:")
            text: i18n("Hide the widget when no sandboxes are running")
        }
        Hint {
            text: i18n("It reappears while you edit the panel, so you can still move or configure it.")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Sandbox information")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Refresh every:")
            QQC2.SpinBox {
                id: pollSeconds
                from: 5
                to: 3600
                stepSize: 5
            }
            QQC2.Label {
                text: i18np("second", "seconds", pollSeconds.value)
            }
        }
        Hint {
            text: i18n("How often the widget checks which sandboxes on this computer exist and whether they are running. Opening the popup also checks, unless the last check was in the past 10 seconds.")
        }
        QQC2.CheckBox {
            id: showResources
            Kirigami.FormData.label: i18n("CPU and memory:")
            text: i18n("Show the CPUs and memory each running sandbox has")
        }
        Hint {
            text: i18n("Checked inside each running sandbox, only while the popup is open.")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Computers")
        }
        QQC2.CheckBox {
            id: showLocal
            Kirigami.FormData.label: i18n("This computer:")
            text: i18n("Show sandboxes running on this computer")
        }
        // Every host to offer: ticked ones, ones added by hand, and ones found in
        // ~/.ssh/config. Only ticked hosts are checked.
        ColumnLayout {
            Kirigami.FormData.label: i18n("Other computers:")
            Kirigami.FormData.buddyFor: hostField
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: page.offeredHosts
                // A host with its tick box, tags and test result, then one indented row
                // per sandbox on it or SSH entry that reaches one through it.
                delegate: ColumnLayout {
                    id: hostRow
                    required property string modelData
                    readonly property bool added: page.cfg_addedHosts.includes(modelData)
                    readonly property var check: page.hostChecks[modelData] || ({})
                    readonly property bool jumpOnly: !!check.missing && ((page.hostNotes[modelData] || {}).jumpFor || []).length > 0
                    Layout.fillWidth: true
                    spacing: 0

                    RowLayout {
                        QQC2.CheckBox {
                            text: hostRow.modelData
                            checked: page.cfg_remoteHosts.includes(hostRow.modelData)
                            onToggled: {
                                page.cfg_remoteHosts = checked ? page.cfg_remoteHosts.concat([hostRow.modelData]) : page.cfg_remoteHosts.filter(h => h !== hostRow.modelData);
                                if (checked) {
                                    page.checkHost(hostRow.modelData);
                                }
                            }
                        }
                        Repeater {
                            model: page.hostTags(hostRow.modelData)
                            delegate: Tag {
                                required property var modelData
                                text: modelData.text
                                tip: modelData.tip
                            }
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        // Spinner while connecting, then a tick or a warning and a word or two.
                        QQC2.BusyIndicator {
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            padding: 0
                            visible: hostRow.check.state === "checking"
                            running: visible
                        }
                        RowLayout {
                            visible: hostRow.check.state === "ok" || hostRow.check.state === "error"
                            spacing: Kirigami.Units.smallSpacing
                            Kirigami.Icon {
                                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                                source: hostRow.check.state === "ok" ? "dialog-ok-apply" : hostRow.jumpOnly ? "dialog-information" : "dialog-warning"
                                color: hostRow.check.state === "ok" ? Kirigami.Theme.positiveTextColor : hostRow.jumpOnly ? Kirigami.Theme.textColor : Kirigami.Theme.negativeTextColor
                                isMask: true
                            }
                            QQC2.Label {
                                text: hostRow.check.label || ""
                                textFormat: Text.PlainText
                                font: Kirigami.Theme.smallFont
                                opacity: 0.8
                            }
                            HoverHandler {
                                id: statusHover
                            }
                            QQC2.ToolTip.text: hostRow.check.text || ""
                            QQC2.ToolTip.visible: statusHover.hovered && !!hostRow.check.text
                        }
                        QQC2.ToolButton {
                            visible: hostRow.added
                            icon.name: "list-remove"
                            text: i18n("Remove %1 from the list", hostRow.modelData)
                            display: QQC2.AbstractButton.IconOnly
                            QQC2.ToolTip.text: text
                            QQC2.ToolTip.visible: hovered
                            onClicked: {
                                page.cfg_addedHosts = page.cfg_addedHosts.filter(h => h !== hostRow.modelData);
                                page.cfg_remoteHosts = page.cfg_remoteHosts.filter(h => h !== hostRow.modelData);
                            }
                        }
                    }
                    // └ sandbox  ← your-ssh-host  [sbx proxy]
                    Repeater {
                        model: page.hostChildren(hostRow.modelData)
                        delegate: RowLayout {
                            id: child
                            required property var modelData
                            Layout.leftMargin: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing
                            spacing: Kirigami.Units.smallSpacing
                            opacity: child.modelData.dim ? 0.6 : 1
                            QQC2.Label {
                                text: "└"
                                opacity: 0.4
                            }
                            Kirigami.Icon {
                                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                                source: child.modelData.warn ? "dialog-warning" : Qt.resolvedUrl("../icons/whale-sandbox-symbolic.svg")
                                isMask: true
                                color: child.modelData.warn ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                            }
                            QQC2.Label {
                                text: child.modelData.name
                                textFormat: Text.PlainText
                            }
                            QQC2.Label {
                                visible: child.modelData.entry !== ""
                                text: "← " + child.modelData.entry
                                textFormat: Text.PlainText
                                font: Kirigami.Theme.smallFont
                                opacity: 0.7
                            }
                            Tag {
                                text: child.modelData.tag
                                tip: child.modelData.tip
                            }
                        }
                    }
                }
            }
            RowLayout {
                QQC2.TextField {
                    id: hostField
                    Layout.fillWidth: true
                    placeholderText: i18n("SSH host, e.g. dev-server")
                    validator: RegularExpressionValidator {
                        regularExpression: /[A-Za-z0-9_][A-Za-z0-9._@:-]*/
                    }
                    onAccepted: addButton.clicked()
                }
                QQC2.Button {
                    id: addButton
                    icon.name: "list-add"
                    text: i18n("Add")
                    enabled: hostField.acceptableInput
                    onClicked: {
                        const host = hostField.text.trim();
                        if (!page.cfg_addedHosts.includes(host)) {
                            page.cfg_addedHosts = page.cfg_addedHosts.concat([host]);
                        }
                        if (!page.cfg_remoteHosts.includes(host)) {
                            page.cfg_remoteHosts = page.cfg_remoteHosts.concat([host]);
                        }
                        page.checkHost(host);
                        hostField.clear();
                    }
                }
            }
            QQC2.Button {
                icon.name: "edit-find"
                text: page.foundHosts === null ? i18n("Find hosts in ~/.ssh/config") : i18np("Found %1 host in ~/.ssh/config", "Found %1 hosts in ~/.ssh/config", page.foundHosts.length)
                onClicked: page.findHosts(true)
            }
        }
        Hint {
            text: i18n("SSH key login only; password login is not supported. Connect once with \"ssh HOST\" in a terminal first.")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Check other computers every:")
            QQC2.SpinBox {
                id: remotePollSeconds
                from: 10
                to: 3600
                stepSize: 10
            }
            QQC2.Label {
                text: i18np("second", "seconds", remotePollSeconds.value)
            }
        }
        Hint {
            text: i18n("Each check is one SSH connection, or a message on the open one.")
        }
        QQC2.TextField {
            id: remoteSbxPath
            Kirigami.FormData.label: i18n("sbx on other computers:")
            placeholderText: "sbx"
        }
        Hint {
            text: i18n("Leave as \"sbx\" unless an SSH host says it cannot find it; then give the full path that \"type -p sbx\" prints on that computer.")
        }
        QQC2.CheckBox {
            id: reuseSsh
            Kirigami.FormData.label: i18n("Connections:")
            text: i18n("Keep each SSH connection open between checks")
        }
        Hint {
            text: i18n("Makes each check quicker and lighter. The connection closes a minute after the last check.")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Programs")
        }
        QQC2.TextField {
            id: sbxPath
            Kirigami.FormData.label: i18n("sbx program:")
            placeholderText: "sbx"
        }
        Hint {
            text: i18n("The Docker Sandboxes command-line tool. Leave as \"sbx\" unless the widget says it cannot find it; then give the full path that \"type -p sbx\" prints in a terminal.")
        }
        QQC2.ComboBox {
            id: editorChoice
            Kirigami.FormData.label: i18n("Code editor:")
            textRole: "text"
            model: page.editorPresets
            Component.onCompleted: page.syncEditorChoice()
            onActivated: index => {
                page.customEditorChosen = index === page.editorPresets.length - 1;
                if (page.customEditorChosen) {
                    editorCommand.forceActiveFocus();
                } else {
                    editorCommand.text = page.editorPresets[index].command;
                }
            }
        }
        QQC2.TextField {
            id: editorCommand
            Kirigami.FormData.label: i18n("Code editor command:")
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            placeholderText: "code --remote ssh-remote+{host} {path}"
            onTextChanged: page.syncEditorChoice()
        }
        Hint {
            text: i18n("Used by the code editor button. Pick an editor to fill in its command, or choose Custom and type your own. {host} becomes the sandbox's SSH host (NAME.sbx), {name} its name and {path} its workspace folder. Editors that connect over SSH need \"sbx setup ssh\" run once.")
        }
        QQC2.TextField {
            id: terminalCommand
            Kirigami.FormData.label: i18n("Terminal command:")
            placeholderText: i18n("Terminal from System Settings")
        }
        Hint {
            text: i18n("Used by the Terminal button. Leave empty to use the terminal chosen in System Settings. Otherwise give the command that opens a program in a new window; the sandbox shell command is added to the end, e.g. \"konsole -e\", \"kitty\" or \"gnome-terminal --\".")
        }
    }
}

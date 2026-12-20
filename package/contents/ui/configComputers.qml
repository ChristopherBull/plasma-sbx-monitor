import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

ConfigPage {
    id: page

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
        const tagOf = entry => i18n("ProxyCommand");
        const routeOf = entry => i18n("Your SSH host %1 has a ProxyCommand that connects to %3 and runs \"sbx ssh proxy %2\" there, which passes SSH to that sandbox. The code editor opens the sandbox through it.", entry.alias, entry.target, host);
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
        const remote = "sh -c " + quote(remotePath + quote(page.cfg_remoteSbxPath.trim() || "sbx") + " ls --json");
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
            // An entry that reaches a sandbox rather than a computer: a ProxyCommand
            // running sbx's SSH proxy over ssh. Returns the computer it goes through.
            const sandboxVia = entry => {
                const proxy = words(entry.proxycommand);
                if (proxy.includes("proxy") && proxy.some(word => /\.sbx$/.test(word))) {
                    return proxy.find(word => entries[word] && word !== entry.alias) || "?";
                }
                return "";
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
                        target: words(entry.proxycommand).find(word => /\.sbx$/.test(word)) || entry.hostname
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
    Kirigami.FormLayout {
        // Every host to offer: ticked ones, ones added by hand, and ones found in
        // ~/.ssh/config. Only ticked hosts are checked.
        ColumnLayout {
            Kirigami.FormData.label: i18n("SSH hosts:")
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
            Kirigami.FormData.label: i18n("Check every:")
            QQC2.SpinBox {
                from: 10
                to: 3600
                stepSize: 10
                value: page.cfg_remotePollSeconds
                onValueModified: page.cfg_remotePollSeconds = value
            }
            QQC2.Label {
                text: i18np("second", "seconds", page.cfg_remotePollSeconds)
            }
        }
        Hint {
            text: i18n("Each check is one SSH connection, or a message on the open one.")
        }
        QQC2.TextField {
            text: page.cfg_remoteSbxPath
            onTextChanged: page.cfg_remoteSbxPath = text
            Kirigami.FormData.label: i18n("sbx program:")
            placeholderText: "sbx"
        }
        Hint {
            text: i18n("Leave as \"sbx\" unless an SSH host says it cannot find it; then give the full path that \"type -p sbx\" prints on that computer.")
        }
        QQC2.CheckBox {
            checked: page.cfg_reuseSshConnections
            onToggled: page.cfg_reuseSshConnections = checked
            Kirigami.FormData.label: i18n("Connections:")
            text: i18n("Keep each SSH connection open between checks")
        }
        Hint {
            text: i18n("Makes each check quicker and lighter. The connection closes a minute after the last check.")
        }
    }
}

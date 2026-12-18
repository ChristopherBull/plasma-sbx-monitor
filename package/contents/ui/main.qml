import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    // Sandboxes as reported by `sbx ls --json`, by name. The popup applies the
    // chosen sort order and filter.
    property var sandboxes: []
    // Time of the last listing, in ms, so relative times ("3 minutes ago") update.
    property double now: Date.now()
    // Emitted after every successful listing, even when nothing changed.
    signal listed
    // Allocation per running sandbox id: { cpus, memKiB } or { failed: true }.
    property var allocations: ({})
    property string errorText: ""
    property bool loaded: false
    // True while the popup (or the full view on the desktop) is on screen.
    property bool detailsVisible: false
    // Action in progress per sandbox name: "starting", "stopping" or "removing".
    property var busy: ({})
    // Last failed action per sandbox name, shown under that sandbox.
    property var actionErrors: ({})
    // Whether `sbx setup ssh` has been run and the code editor's program is available.
    property bool sshReady: false
    property bool editorAvailable: false
    // The code editor command from the settings, with {host}, {name} and {path}
    // standing for the sandbox's SSH host, its name and its workspace.
    readonly property string editorCommand: Plasmoid.configuration.editorCommand.trim()
    // The program the editor command runs, e.g. "code".
    readonly property string editorProgram: (editorCommand.match(/^\S+/) || [""])[0]
    // Only commands that connect over SSH need `sbx setup ssh`.
    readonly property bool editorNeedsSsh: editorCommand.includes("{host}")

    // True when the sbx command itself could not be found or run.
    property bool sbxMissing: false
    readonly property string installUrl: "https://docs.docker.com/ai/sandboxes/"

    readonly property int runningCount: sandboxes.filter(s => s.status === "running").length
    readonly property string summary: {
        if (sbxMissing) {
            return i18n("sbx not found");
        }
        if (errorText) {
            return i18n("Could not read sandbox status");
        }
        return loaded ? i18np("%1 sandbox running", "%1 sandboxes running", runningCount) : i18n("Checking…");
    }

    // Used where Plasma shows the widget's icon outside the panel, such as the
    // system tray's list of hidden items.
    Plasmoid.icon: Plasmoid.configuration.iconDesign === "theme" ? "folder-docker-symbolic" : Qt.resolvedUrl("../icons/whale-" + Plasmoid.configuration.iconDesign + "-symbolic.svg").toString()
    // "Hide when nothing is running" is in effect.
    readonly property bool idleHidden: Plasmoid.configuration.hideWhenIdle && loaded && !errorText && runningCount === 0

    // Plasmoid.status is set imperatively, never bound: Plasma's popup sets it to
    // RequiresAttention while open and restores the old value when closed, which
    // would silently break a binding and leave the widget showing.
    function applyStatus() {
        if (!expanded) {
            Plasmoid.status = idleHidden ? PlasmaCore.Types.HiddenStatus : PlasmaCore.Types.ActiveStatus;
        }
    }
    onIdleHiddenChanged: applyStatus()
    // Re-apply once the popup has closed and Plasma has restored its saved status.
    onExpandedChanged: {
        if (!expanded)
            statusTimer.restart();
    }
    Component.onCompleted: applyStatus()

    Timer {
        id: statusTimer
        interval: 250
        onTriggered: root.applyStatus()
    }

    toolTipMainText: i18n("Docker Sandboxes")
    toolTipSubText: summary

    compactRepresentation: CompactRepresentation {
        monitor: root
    }
    fullRepresentation: FullRepresentation {
        monitor: root
    }

    // Plasma may not inherit PATH additions made in a shell's own config (e.g. fish).
    readonly property string pathPrefix: 'PATH="$PATH:$HOME/.local/bin:/usr/local/bin:/home/linuxbrew/.linuxbrew/bin" '
    readonly property string sbx: shellQuote(Plasmoid.configuration.sbxPath.trim() || "sbx")
    readonly property string listCommand: pathPrefix + "timeout 15 " + sbx + " ls --json"

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'";
    }

    function refresh() {
        runner.run(listCommand, handleList);
    }

    function handleList(exitCode, stdout, stderr) {
        let parsed;
        // `timeout` exits 127 when the command is not found and 126 when it can't run.
        sbxMissing = exitCode === 127 || exitCode === 126;
        try {
            if (sbxMissing) {
                throw new Error(i18n("The sbx command \"%1\" could not be found or run.", Plasmoid.configuration.sbxPath.trim() || "sbx"));
            }
            if (exitCode !== 0) {
                throw new Error(exitCode === 124 ? i18n("sbx did not respond within 15 seconds") : stderr.trim() || i18n("sbx exited with code %1", exitCode));
            }
            parsed = JSON.parse(stdout.trim() || "[]") || [];
            if (!Array.isArray(parsed)) {
                throw new Error(i18n("Unexpected output from sbx"));
            }
        } catch (e) {
            errorText = e.message;
            sandboxes = [];
            allocations = {};
            return;
        }
        errorText = "";
        loaded = true;
        // Also re-assert on every check, in case anything else changed the status.
        applyStatus();

        const next = parsed.map(s => ({
                    id: s.id || s.name,
                    name: s.name,
                    agent: s.agent || "",
                    status: s.status || "",
                    // Workspaces may carry a ":ro" or ":rw" suffix.
                    workspace: ((s.workspaces && s.workspaces[0]) || "").replace(/:r[ow]$/, ""),
                    ports: (s.ports || []).map(p => ({
                                host: p.host_port,
                                sandbox: p.sandbox_port,
                                protocol: p.protocol || "tcp",
                                url: portUrl(p)
                            })).sort((a, b) => a.host - b.host),
                    createdAt: parseTime(s.created_at),
                    lastUsedAt: parseTime(s.last_used_at)
                })).sort((a, b) => a.name.localeCompare(b.name));
        now = Date.now();

        // Only touch the UI when something really changed, so idle polls never repaint.
        if (JSON.stringify(next) !== JSON.stringify(sandboxes)) {
            sandboxes = next;
        }

        // Allocation is fixed while a sandbox runs; forget it once it stops.
        const kept = {};
        for (const s of next) {
            if (s.status === "running" && allocations[s.id]) {
                kept[s.id] = allocations[s.id];
            }
        }
        if (Object.keys(kept).length !== Object.keys(allocations).length) {
            allocations = kept;
        }

        // IMPORTANT: `sbx exec` STARTS a stopped sandbox. Only ever call it from here,
        // straight after a listing that said the sandbox is running.
        if (detailsVisible && Plasmoid.configuration.showResources) {
            next.filter(s => s.status === "running" && !allocations[s.id]).forEach(queryResources);
        }
        listed();
    }

    // sbx times are RFC 3339 strings, possibly with nanoseconds, which Date.parse
    // can't read, so the fraction is cut to milliseconds. Returns ms, or 0 if unknown.
    function parseTime(value) {
        if (typeof value === "number") {
            return value < 1e12 ? value * 1000 : value;
        }
        const time = Date.parse(String(value || "").replace(/(\.\d{3})\d+/, "$1"));
        // Go's zero time (year 1) means "never".
        return isNaN(time) || time < Date.UTC(2000, 0, 1) ? 0 : time;
    }

    function ageText(time) {
        const minutes = Math.floor(Math.max(0, now - time) / 60000);
        const hours = Math.floor(minutes / 60);
        const days = Math.floor(hours / 24);
        if (minutes < 1) {
            return i18n("just now");
        }
        if (minutes < 60) {
            return i18np("%1 minute ago", "%1 minutes ago", minutes);
        }
        if (hours < 24) {
            return i18np("%1 hour ago", "%1 hours ago", hours);
        }
        if (days < 14) {
            return i18np("%1 day ago", "%1 days ago", days);
        }
        if (days < 60) {
            return i18np("%1 week ago", "%1 weeks ago", Math.floor(days / 7));
        }
        return i18np("%1 month ago", "%1 months ago", Math.floor(days / 30));
    }

    // The line on each card that shows what the list is sorted by.
    function sortValueText(sandbox) {
        switch (Plasmoid.configuration.sortOrder) {
        case "recent":
            return sandbox.lastUsedAt ? i18n("Last used %1", ageText(sandbox.lastUsedAt)) : "";
        case "newest":
        case "oldest":
            return sandbox.createdAt ? i18n("Created %1", ageText(sandbox.createdAt)) : "";
        }
        return "";
    }

    // Sandbox names in the chosen order. Recently used falls back to creation time
    // for sandboxes never used; ties go by name.
    function sortedNames(list) {
        const order = Plasmoid.configuration.sortOrder;
        const runningFirst = Plasmoid.configuration.runningFirst;
        const key = s => order === "recent" ? (s.lastUsedAt || s.createdAt) : s.createdAt;
        return list.slice().sort((a, b) => {
            if (runningFirst && (a.status === "running") !== (b.status === "running")) {
                return a.status === "running" ? -1 : 1;
            }
            if (order === "oldest") {
                return key(a) - key(b) || a.name.localeCompare(b.name);
            }
            if (order === "recent" || order === "newest") {
                return key(b) - key(a) || a.name.localeCompare(b.name);
            }
            return a.name.localeCompare(b.name);
        }).map(s => s.name);
    }

    function queryResources(sandbox) {
        const probe = "nproc; grep MemTotal: /proc/meminfo";
        const command = pathPrefix + "timeout 15 " + sbx + " exec --no-progress " + shellQuote(sandbox.name) + " sh -c " + shellQuote(probe);
        runner.run(command, (exitCode, stdout) => {
            const match = stdout.match(/^\s*(\d+)\s+MemTotal:\s+(\d+)/);
            const entry = exitCode === 0 && match ? {
                cpus: parseInt(match[1]),
                memKiB: parseInt(match[2])
            } : {
                failed: true
            };
            allocations = Object.assign({}, allocations, {
                [sandbox.id]: entry
            });
        });
    }

    function resourceText(sandbox) {
        const r = allocations[sandbox.id];
        if (sandbox.status !== "running" || !Plasmoid.configuration.showResources) {
            return "";
        }
        if (!r) {
            return i18n("Checking allocation…");
        }
        return r.failed ? i18n("Allocation unavailable") : i18np("%1 CPU", "%1 CPUs", r.cpus) + " · " + i18n("%1 GiB memory", (r.memKiB / 1048576).toFixed(1));
    }

    // `sbx setup ssh` makes `ssh NAME.sbx` go through `sbx ssh proxy`.
    function checkEditorSupport() {
        const editorCheck = editorProgram ? "command -v " + shellQuote(editorProgram) + " >/dev/null && echo editor; " : "";
        const command = pathPrefix + "ssh -G sbx-monitor-probe.sbx 2>/dev/null | grep -qiE '^proxycommand .*sbx.* ssh proxy' && echo ssh; " + editorCheck + "true";
        runner.run(command, (exitCode, stdout) => {
            const found = stdout.split(/\s+/);
            sshReady = found.includes("ssh");
            editorAvailable = found.includes("editor");
        });
    }
    onEditorProgramChanged: {
        if (detailsVisible) {
            checkEditorSupport();
        }
    }

    function setEntry(map, key, value) {
        const copy = Object.assign({}, map);
        if (value === undefined) {
            delete copy[key];
        } else {
            copy[key] = value;
        }
        return copy;
    }

    // Runs an sbx action for one sandbox, then refreshes the list straight away.
    function runAction(sandbox, state, args, seconds) {
        if (busy[sandbox.name]) {
            return;
        }
        busy = setEntry(busy, sandbox.name, state);
        actionErrors = setEntry(actionErrors, sandbox.name, undefined);
        const command = pathPrefix + "timeout " + seconds + " " + sbx + " " + args + " " + shellQuote(sandbox.name);
        runner.run(command, (exitCode, stdout, stderr) => {
            busy = setEntry(busy, sandbox.name, undefined);
            if (exitCode !== 0) {
                const reason = exitCode === 124 ? i18n("timed out") : (stderr.trim().split("\n").pop() || i18n("exit code %1", exitCode));
                actionErrors = setEntry(actionErrors, sandbox.name, reason);
            }
            refresh();
        });
    }

    function startSandbox(sandbox) {
        runAction(sandbox, "starting", "run --detach --no-progress --name", 120);
    }

    function stopSandbox(sandbox) {
        runAction(sandbox, "stopping", "stop", 60);
    }

    // Only offered for stopped sandboxes; the popup asks for confirmation first.
    function removeSandbox(sandbox) {
        runAction(sandbox, "removing", "rm --force", 60);
    }

    // Runs the configured editor command, with each placeholder replaced by
    // its shell-quoted value. Quoted pieces join up, so "ssh://{host}{path}"
    // still makes one argument.
    // Browser address for a published port. Ports on every address or on loopback
    // open as localhost; one bound to a specific address opens on that address.
    // UDP ports can't be opened in a browser, so they get no address.
    function portUrl(port) {
        if (!(port.protocol || "tcp").startsWith("tcp")) {
            return "";
        }
        const ip = port.host_ip || "";
        const local = ["", "0.0.0.0", "::", "127.0.0.1", "::1"].includes(ip);
        const host = local ? "localhost" : ip.includes(":") ? "[" + ip + "]" : ip;
        return "http://" + host + ":" + port.host_port;
    }

    function openInEditor(sandbox) {
        const values = {
            host: sandbox.name + ".sbx",
            name: sandbox.name,
            path: sandbox.workspace || "/"
        };
        const editor = editorCommand.replace(/\{(host|name|path)\}/g, (match, key) => shellQuote(values[key]));
        const command = pathPrefix + "setsid -f sh -c " + shellQuote(editor) + " >/dev/null 2>&1";
        runner.run(command, () => {});
    }

    // Opens an interactive shell in the sandbox's workspace, in a terminal window.
    // Uses the terminal chosen in System Settings unless one is configured.
    function openTerminal(sandbox) {
        const shell = sbx + " exec -it" + (sandbox.workspace ? " -w " + shellQuote(sandbox.workspace) : "") + " " + shellQuote(sandbox.name) + " sh -c " + shellQuote("command -v bash >/dev/null && exec bash || exec sh");
        const custom = Plasmoid.configuration.terminalCommand.trim();
        const command = custom ? pathPrefix + "setsid -f " + custom + " " + shell + " >/dev/null 2>&1" : pathPrefix + "t=$(kreadconfig6 --file kdeglobals --group General --key TerminalApplication 2>/dev/null); " + "setsid -f ${t:-konsole} -e " + shell + " >/dev/null 2>&1";
        runner.run(command, () => {});
    }

    onDetailsVisibleChanged: {
        if (detailsVisible) {
            checkEditorSupport();
            // Retry failed lookups each time the popup is opened.
            const kept = {};
            for (const id in allocations) {
                if (!allocations[id].failed) {
                    kept[id] = allocations[id];
                }
            }
            allocations = kept;
            refresh();
        }
    }
    onListCommandChanged: refresh()

    Timer {
        interval: Math.max(5, Plasmoid.configuration.pollSeconds) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // Runs shell commands. A command that is still in flight is not started twice.
    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        property var callbacks: ({})

        function run(command, callback) {
            if (callbacks[command]) {
                return;
            }
            callbacks[command] = callback;
            connectSource(command);
        }

        onNewData: (source, data) => {
            const callback = callbacks[source];
            delete callbacks[source];
            disconnectSource(source);
            if (callback) {
                callback(data["exit code"], data["stdout"] || "", data["stderr"] || "");
            }
        }
    }
}

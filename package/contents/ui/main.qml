import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    // Sandboxes as reported by `sbx ls --json`, running ones first.
    property var sandboxes: []
    // Allocation per running sandbox id: { cpus, memKiB } or { failed: true }.
    property var resources: ({})
    property string errorText: ""
    property bool loaded: false
    // True while the popup (or the full view on the desktop) is on screen.
    property bool detailsVisible: false

    readonly property int runningCount: sandboxes.filter(s => s.status === "running").length
    readonly property string summary: {
        if (errorText) {
            return i18n("Could not read sandbox status");
        }
        return loaded ? i18np("%1 sandbox running", "%1 sandboxes running", runningCount) : i18n("Checking…");
    }

    Plasmoid.icon: "folder-docker-symbolic"
    Plasmoid.status: Plasmoid.configuration.hideWhenIdle && loaded && !errorText && runningCount === 0
        ? PlasmaCore.Types.HiddenStatus : PlasmaCore.Types.ActiveStatus
    toolTipMainText: i18n("Docker Sandboxes")
    toolTipSubText: summary

    compactRepresentation: CompactRepresentation { monitor: root }
    fullRepresentation: FullRepresentation { monitor: root }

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
        try {
            if (exitCode !== 0) {
                throw new Error(exitCode === 124 ? i18n("sbx did not respond within 15 seconds")
                                                 : stderr.trim() || i18n("sbx exited with code %1", exitCode));
            }
            parsed = JSON.parse(stdout.trim() || "[]") || [];
            if (!Array.isArray(parsed)) {
                throw new Error(i18n("Unexpected output from sbx"));
            }
        } catch (e) {
            errorText = e.message;
            sandboxes = [];
            resources = {};
            return;
        }
        errorText = "";
        loaded = true;

        const next = parsed.map(s => ({
            id: s.id || s.name,
            name: s.name,
            agent: s.agent || "",
            status: s.status || "",
            workspace: (s.workspaces && s.workspaces[0]) || "",
            ports: (s.ports || []).map(p => p.host_port + " → " + p.sandbox_port)
        })).sort((a, b) => (b.status === "running") - (a.status === "running") || a.name.localeCompare(b.name));

        // Only touch the UI when something really changed, so idle polls never repaint.
        if (JSON.stringify(next) !== JSON.stringify(sandboxes)) {
            sandboxes = next;
        }

        // Allocation is fixed while a sandbox runs; forget it once it stops.
        const kept = {};
        for (const s of next) {
            if (s.status === "running" && resources[s.id]) {
                kept[s.id] = resources[s.id];
            }
        }
        if (Object.keys(kept).length !== Object.keys(resources).length) {
            resources = kept;
        }

        // IMPORTANT: `sbx exec` STARTS a stopped sandbox. Only ever call it from here,
        // straight after a listing that said the sandbox is running.
        if (detailsVisible && Plasmoid.configuration.showResources) {
            next.filter(s => s.status === "running" && !resources[s.id]).forEach(queryResources);
        }
    }

    function queryResources(sandbox) {
        const probe = "nproc; grep MemTotal: /proc/meminfo";
        const command = pathPrefix + "timeout 15 " + sbx + " exec --no-progress "
            + shellQuote(sandbox.name) + " sh -c " + shellQuote(probe);
        runner.run(command, (exitCode, stdout) => {
            const match = stdout.match(/^\s*(\d+)\s+MemTotal:\s+(\d+)/);
            const entry = exitCode === 0 && match
                ? { cpus: parseInt(match[1]), memKiB: parseInt(match[2]) } : { failed: true };
            resources = Object.assign({}, resources, { [sandbox.id]: entry });
        });
    }

    function resourceText(sandbox) {
        const r = resources[sandbox.id];
        if (sandbox.status !== "running" || !Plasmoid.configuration.showResources) {
            return "";
        }
        if (!r) {
            return i18n("Checking allocation…");
        }
        return r.failed ? i18n("Allocation unavailable")
                        : i18np("%1 CPU", "%1 CPUs", r.cpus) + " · " + i18n("%1 GiB memory", (r.memKiB / 1048576).toFixed(1));
    }

    onDetailsVisibleChanged: {
        if (detailsVisible) {
            // Retry failed lookups each time the popup is opened.
            const kept = {};
            for (const id in resources) {
                if (!resources[id].failed) {
                    kept[id] = resources[id];
                }
            }
            resources = kept;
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

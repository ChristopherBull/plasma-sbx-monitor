import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import "Editors.js" as Editors
import "SshLogin.js" as SshLogin

PlasmoidItem {
    id: root

    // Sandboxes from every enabled computer, as reported by `sbx ls --json`. Each has
    // `host` ("" for this computer, otherwise an SSH host) and a unique `key`. The
    // popup applies the chosen sort order and filter.
    property var sandboxes: []
    // Last listing per computer ("" for this computer), by host:
    // { sandboxes, errorText, sbxMissing, loginRefused, jumpFailed, listedAt,
    // checkedAt }. listedAt is the last successful listing; checkedAt the last answer
    // of any kind.
    property var hostStates: ({})
    // qmllint disable missing-property
    readonly property bool showLocal: Plasmoid.configuration.showLocal
    readonly property var remoteHostEntries: Plasmoid.configuration.remoteHosts
    readonly property bool reuseSsh: Plasmoid.configuration.reuseSshConnections
    readonly property string remoteSbx: Plasmoid.configuration.remoteSbxPath.trim() || "sbx"
    // qmllint enable missing-property
    // SSH hosts as typed in the settings, minus blanks and duplicates. Anything that
    // isn't a plain host alias, user@host or address is refused, so it can never be
    // read as an ssh option.
    readonly property var remoteHosts: {
        const seen = [];
        for (const entry of remoteHostEntries || []) {
            const host = String(entry).trim();
            if (host && !seen.includes(host)) {
                seen.push(host);
            }
        }
        return seen;
    }
    // Every computer to check, this one ("") first.
    readonly property var hosts: (showLocal ? [""] : []).concat(remoteHosts)
    readonly property bool hasRemoteHosts: remoteHosts.length > 0

    function validHost(host) {
        return /^[A-Za-z0-9_][A-Za-z0-9._@:-]*$/.test(host);
    }

    function hostLabel(host) {
        return host || i18n("This computer");
    }
    // Time of the last listing, in ms, so relative times ("3 minutes ago") update.
    property double now: Date.now()
    // Emitted after every successful listing, even when nothing changed.
    signal listed
    // Allocation per running sandbox key: { cpus, memKiB } or { failed: true }.
    property var allocations: ({})
    // Computers whose last check failed.
    readonly property var failedHosts: hosts.filter(h => hostStates[h] && hostStates[h].errorText)
    // Why each computer that refused the login did so, by host: { state, socket, keys }
    // from SshLogin.parse().
    property var loginProblems: ({})
    readonly property string sshHelpUrl: "https://github.com/ChristopherBull/plasma-sbx-monitor/blob/main/docs/ssh-keys.md"
    // Set only when nothing could be listed at all; a single failing computer
    // among several shows in the popup instead.
    readonly property string errorText: {
        if (hosts.length === 0) {
            return i18n("No computers to check. Turn on this computer or add an SSH host in the settings.");
        }
        if (failedHosts.length < hosts.length) {
            return "";
        }
        return hosts.length === 1 ? hostStates[hosts[0]].errorText : i18n("None of the computers could be checked.");
    }
    readonly property bool loaded: hosts.some(h => hostStates[h] && hostStates[h].listedAt > 0)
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
    // standing for the sandbox's SSH host, its name and its workspace. Empty
    // means Automatic: the command of an installed editor, once one is found.
    readonly property string configuredEditor: Plasmoid.configuration.editorCommand.trim()
    readonly property bool editorAuto: configuredEditor === ""
    property string autoEditorCommand: ""
    readonly property string editorCommand: editorAuto ? autoEditorCommand : configuredEditor
    // The program the editor command runs, e.g. "code".
    readonly property string editorProgram: (editorCommand.match(/^\S+/) || [""])[0]
    // Only commands that connect over SSH need `sbx setup ssh`.
    readonly property bool editorNeedsSsh: editorCommand.includes("{host}")

    // True when only this computer is checked and its sbx command could not be
    // found or run.
    readonly property bool sbxMissing: hosts.length === 1 && hosts[0] === "" && !!hostStates[""] && !!hostStates[""].sbxMissing
    readonly property string installUrl: "https://docs.docker.com/ai/sandboxes/"

    readonly property int runningCount: sandboxes.filter(s => s.status === "running").length

    // Short name for a computer in the panel strip: no user@ and no domain.
    function shortHostName(host) {
        const name = host.replace(/^.*@/, "");
        return /^[0-9.]+$/.test(name) || name.includes(":") ? name : name.replace(/\..*$/, "");
    }

    function runningOn(hosts) {
        return sandboxes.filter(s => s.status === "running" && hosts.includes(s.host)).length;
    }

    // What the panel strip shows after "SBX", by the stripCounts setting:
    // { value, extras: [{ label, value, running, failed }] }. "SBX" itself shows the
    // total, or this computer's count when other computers are shown separately.
    readonly property var stripParts: {
        // qmllint disable missing-property
        const mode = hasRemoteHosts ? Plasmoid.configuration.stripCounts : "total";
        const chosen = Plasmoid.configuration.stripHosts;
        // qmllint enable missing-property
        if (mode === "total") {
            return {
                value: String(runningCount),
                extras: []
            };
        }
        const local = showLocal ? String(runningOn([""])) : "";
        if (mode === "remote") {
            const n = runningOn(remoteHosts);
            const failed = remoteHosts.length > 0 && remoteHosts.every(h => failedHosts.includes(h));
            return {
                value: local,
                extras: [
                    {
                        label: i18nc("Panel strip label for sandboxes on other computers", "SSH"),
                        value: String(n),
                        running: n > 0,
                        failed: failed
                    }
                ]
            };
        }
        const shown = mode === "chosen" ? remoteHosts.filter(h => (chosen || []).includes(h)) : remoteHosts;
        return {
            value: local,
            extras: shown.map(h => {
                const n = runningOn([h]);
                return {
                    label: shortHostName(h),
                    value: String(n),
                    running: n > 0,
                    failed: failedHosts.includes(h)
                };
            })
        };
    }
    readonly property string summary: {
        if (sbxMissing) {
            return i18n("sbx not found");
        }
        if (errorText) {
            return i18n("Could not read sandbox status");
        }
        return loaded ? i18np("%1 sandbox running", "%1 sandboxes running", runningCount) : i18n("Checking…");
    }
    // The tooltip adds which computers could not be checked.
    readonly property string toolTipSummary: {
        if (hosts.some(h => loginProblems[h] && loginProblems[h].state === "locked")) {
            return summary + "\n" + i18n("Your SSH key is locked. Open to unlock it.");
        }
        if (errorText || failedHosts.length === 0) {
            return summary;
        }
        return summary + "\n" + i18np("Could not check %2", "Could not check %1 computers: %2", failedHosts.length, failedHosts.map(hostLabel).join(", "));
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
    Component.onCompleted: {
        applyStatus();
        // Also checked each time the popup opens, in case an editor was installed.
        checkEditorSupport();
    }

    Timer {
        id: statusTimer
        interval: 250
        onTriggered: root.applyStatus()
    }

    toolTipMainText: i18n("Docker Sandboxes")
    toolTipSubText: toolTipSummary

    compactRepresentation: CompactRepresentation {
        monitor: root
    }
    fullRepresentation: FullRepresentation {
        monitor: root
    }

    // Plasma may not inherit PATH additions made in a shell's own config (e.g. fish).
    readonly property string pathPrefix: 'PATH="$PATH:$HOME/.local/bin:/usr/local/bin:/home/linuxbrew/.linuxbrew/bin" '
    readonly property string sbx: shellQuote(Plasmoid.configuration.sbxPath.trim() || "sbx")
    // On other computers sbx runs through `sh -c`, whatever the login shell is.
    readonly property string remotePathPrefix: 'PATH="$PATH:$HOME/.local/bin:/usr/local/bin:/home/linuxbrew/.linuxbrew/bin:/usr/lib/docker-sbx/bin" '
    // Options for every non-interactive ssh call. BatchMode makes ssh fail instead of
    // asking for a password, passphrase or unknown host key; host key checking and
    // everything else in ~/.ssh/config still apply. It does not reach a jump host's own
    // ssh, so sbxCommand() also rules out password windows. When reusing connections, one
    // connection per host stays open for a minute after the last check, with its
    // socket in the private runtime directory.
    readonly property string sshOptions: "-T -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=5 -o ServerAliveCountMax=2" + (reuseSsh ? ' -o ControlMaster=auto -o ControlPersist=60 -o "ControlPath=${XDG_RUNTIME_DIR:-$HOME/.ssh}/sbx-monitor-%C"' : "")

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'";
    }

    // A shell command that runs sbx with `args` (already shell-quoted) on `host`,
    // giving up after `seconds`. On another computer it goes over ssh: the remote
    // command is quoted once for that computer's shell and once more for this one.
    function sbxCommand(host, args, seconds) {
        if (!host) {
            return pathPrefix + "timeout " + seconds + " " + sbx + " " + args;
        }
        const remote = "sh -c " + shellQuote(remotePathPrefix + shellQuote(remoteSbx) + " " + args);
        return pathPrefix + "timeout " + seconds + " env SSH_ASKPASS_REQUIRE=never ssh " + sshOptions + " -- " + shellQuote(host) + " " + shellQuote(remote);
    }

    function listCommand(host) {
        return sbxCommand(host, "ls --json", host ? 20 : 15);
    }

    function refresh() {
        for (const host of hosts) {
            refreshHost(host);
        }
    }

    function refreshHost(host) {
        if (host && !validHost(host)) {
            setHostState(host, {
                sandboxes: [],
                errorText: i18n("\"%1\" is not a valid SSH host name.", host),
                listedAt: 0
            });
            return;
        }
        runner.run(listCommand(host), (exitCode, stdout, stderr) => handleList(host, exitCode, stdout, stderr));
    }

    function setHostState(host, state) {
        state.checkedAt = Date.now();
        hostStates = setEntry(hostStates, host, state);
        rebuildSandboxes();
    }

    // Joins every enabled computer's sandboxes into one list, touching the UI only
    // when something really changed, so idle polls never repaint.
    function rebuildSandboxes() {
        let next = [];
        for (const host of hosts) {
            const state = hostStates[host];
            if (state) {
                next = next.concat(state.sandboxes);
            }
        }
        if (JSON.stringify(next) !== JSON.stringify(sandboxes)) {
            sandboxes = next;
        }
        // Allocation is fixed while a sandbox runs; forget it once it stops.
        const kept = {};
        for (const s of next) {
            if (s.status === "running" && allocations[s.key]) {
                kept[s.key] = allocations[s.key];
            }
        }
        if (Object.keys(kept).length !== Object.keys(allocations).length) {
            allocations = kept;
        }
        // Also re-assert on every check, in case anything else changed the status.
        applyStatus();
    }
    onHostsChanged: {
        rebuildSandboxes();
        refresh();
    }

    // Looks into a refused login, using only what is on this computer.
    function diagnoseLogin(host) {
        const command = pathPrefix + "timeout 15 sh -c " + shellQuote(SshLogin.diagnoseScript) + " sh " + shellQuote(host);
        runner.run(command, (exitCode, stdout) => {
            const state = hostStates[host];
            // The host may have answered, or been unticked, in the meantime.
            if (exitCode !== 0 || !hosts.includes(host) || !state || !state.loginRefused) {
                return;
            }
            const problem = SshLogin.parse(stdout);
            if (state.jumpFailed && problem.keys.length === 0) {
                // Something other than a key, so ssh's own message says the most.
                loginProblems = setEntry(loginProblems, host, undefined);
                return;
            }
            const before = loginProblems[host];
            if (JSON.stringify(problem) !== JSON.stringify(before)) {
                loginProblems = setEntry(loginProblems, host, problem);
            }
            // A key was unlocked, so every computer waiting for one may now answer.
            if (unlockTimer.running && before && problem.keys.length < before.keys.length) {
                finishUnlock();
            }
        });
    }

    // Opens a terminal where ssh-add asks for the passphrase, so the widget never
    // sees it. The terminal closes once the key is unlocked, and stays open on an error.
    function unlockKeys(host) {
        const problem = loginProblems[host];
        if (!problem || problem.keys.length === 0) {
            return;
        }
        const script = 'ssh-add -- "$@" && exit; printf "\\n%s" "$0"; read -r _';
        launchTerminal("env " + shellQuote("SSH_AUTH_SOCK=" + problem.socket) + " sh -c " + shellQuote(script) + " " + shellQuote(i18n("The key is still locked. Press Enter to close.")) + " " + problem.keys.map(shellQuote).join(" "));
        unlockTimer.host = host;
        unlockTimer.checksLeft = 90;
        unlockTimer.restart();
    }

    function finishUnlock() {
        unlockTimer.stop();
        Object.keys(loginProblems).filter(h => hosts.includes(h)).forEach(refreshHost);
    }

    // Watches the agent, not the other computer, for up to three minutes after Unlock.
    Timer {
        id: unlockTimer
        property string host
        property int checksLeft: 0
        interval: 2000
        repeat: true
        onTriggered: {
            if (!root.loginProblems[host]) {
                // An ordinary check got through first.
                root.finishUnlock();
                return;
            }
            if (--checksLeft <= 0) {
                stop();
            }
            root.diagnoseLogin(host);
        }
    }

    function handleList(host, exitCode, stdout, stderr) {
        let parsed;
        const where = hostLabel(host);
        const previous = hostStates[host];
        // `timeout` exits 127 when the command is not found and 126 when it can't
        // run; over ssh the remote shell gives the same codes. ssh itself exits 255
        // when it can't connect or log in.
        const missing = exitCode === 127 || exitCode === 126;
        // With a shared connection, ssh hides what a jump host said, and only reports
        // that the connection to "UNKNOWN" closed. A locked key is a likely cause.
        const jumpFailed = host !== "" && exitCode === 255 && /closed by UNKNOWN/.test(stderr) && !/Permission denied \(/.test(stderr);
        const loginRefused = host !== "" && exitCode === 255 && (jumpFailed || /Permission denied \(/.test(stderr));
        if (!loginRefused && loginProblems[host]) {
            loginProblems = setEntry(loginProblems, host, undefined);
        }
        try {
            if (missing) {
                throw new Error(host ? i18n("The sbx command \"%1\" could not be found or run on %2.", remoteSbx, host) : i18n("The sbx command \"%1\" could not be found or run.", Plasmoid.configuration.sbxPath.trim() || "sbx"));
            }
            if (host && exitCode === 255) {
                throw new Error(i18n("Could not connect to %1: %2", host, stderr.trim().split("\n").pop() || i18n("ssh failed")));
            }
            if (exitCode !== 0) {
                throw new Error(exitCode === 124 ? i18n("%1 did not respond within %2 seconds", host || "sbx", host ? 20 : 15) : stderr.trim().split("\n").pop() || i18n("sbx exited with code %1", exitCode));
            }
            parsed = JSON.parse(stdout.trim() || "[]") || [];
            if (!Array.isArray(parsed)) {
                throw new Error(i18n("Unexpected output from sbx on %1", where));
            }
        } catch (e) {
            setHostState(host, {
                sandboxes: [],
                errorText: e.message,
                sbxMissing: missing,
                loginRefused: loginRefused,
                jumpFailed: jumpFailed,
                listedAt: previous ? previous.listedAt : 0
            });
            if (loginRefused) {
                diagnoseLogin(host);
            }
            return;
        }

        const list = parsed.filter(s => s && s.name).map(s => ({
                    key: host + "/" + s.name,
                    host: host,
                    group: host ? "ssh:" + host : "local",
                    id: s.id || s.name,
                    name: String(s.name),
                    agent: s.agent || "",
                    status: s.status || "",
                    // Workspaces may carry a ":ro" or ":rw" suffix.
                    workspace: ((s.workspaces && s.workspaces[0]) || "").replace(/:r[ow]$/, ""),
                    ports: (s.ports || []).map(p => ({
                                host: p.host_port,
                                sandbox: p.sandbox_port,
                                protocol: p.protocol || "tcp",
                                // Ports on other computers are not opened from here yet.
                                url: host ? "" : portUrl(p)
                            })).sort((a, b) => a.host - b.host),
                    createdAt: parseTime(s.created_at),
                    lastUsedAt: parseTime(s.last_used_at)
                })).sort((a, b) => a.name.localeCompare(b.name));
        now = Date.now();
        setHostState(host, {
            sandboxes: list,
            errorText: "",
            sbxMissing: false,
            listedAt: now
        });

        // IMPORTANT: `sbx exec` STARTS a stopped sandbox. Only ever call it from here,
        // straight after a listing that said the sandbox is running.
        if (detailsVisible && Plasmoid.configuration.showResources) {
            list.filter(s => s.status === "running" && !allocations[s.key]).forEach(queryResources);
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

    // Sandbox keys in the chosen order. Recently used falls back to creation time
    // for sandboxes never used; ties go by name.
    function sortedKeys(list) {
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
        }).map(s => s.key);
    }

    function queryResources(sandbox) {
        const probe = "nproc; grep MemTotal: /proc/meminfo";
        const command = sbxCommand(sandbox.host, "exec --no-progress " + shellQuote(sandbox.name) + " sh -c " + shellQuote(probe), sandbox.host ? 20 : 15);
        runner.run(command, (exitCode, stdout) => {
            const match = stdout.match(/^\s*(\d+)\s+MemTotal:\s+(\d+)/);
            const entry = exitCode === 0 && match ? {
                cpus: parseInt(match[1]),
                memKiB: parseInt(match[2])
            } : {
                failed: true
            };
            allocations = setEntry(allocations, sandbox.key, entry);
        });
    }

    function resourceText(sandbox) {
        const r = allocations[sandbox.key];
        if (sandbox.status !== "running" || !Plasmoid.configuration.showResources) {
            return "";
        }
        if (!r) {
            return i18n("Checking allocation…");
        }
        return r.failed ? i18n("Allocation unavailable") : i18np("%1 CPU", "%1 CPUs", r.cpus) + " · " + i18n("%1 GiB memory", (r.memKiB / 1048576).toFixed(1));
    }

    // Checks that the code editor's program is installed, so its button is only
    // offered when it will work; on Automatic, finds an installed editor.
    // `sbx setup ssh` makes `ssh NAME.sbx` go through `sbx ssh proxy`.
    function checkEditorSupport() {
        const auto = editorAuto;
        const program = (configuredEditor.match(/^\S+/) || [""])[0];
        const editorCheck = auto ? Editors.detectScript() : program ? "command -v " + shellQuote(program) + " >/dev/null && echo editor; " : "";
        const command = pathPrefix + "ssh -G sbx-monitor-probe.sbx 2>/dev/null | grep -qiE '^proxycommand .*sbx.* ssh proxy' && echo ssh; " + Editors.pathSetup + editorCheck + "true";
        runner.run(command, (exitCode, stdout) => {
            const lines = stdout.split("\n").map(line => line.trim());
            sshReady = lines.includes("ssh");
            if (auto) {
                autoEditorCommand = Editors.detect(stdout).command;
                editorAvailable = autoEditorCommand !== "";
            } else {
                editorAvailable = lines.includes("editor");
            }
        });
    }
    onConfiguredEditorChanged: checkEditorSupport()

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
        if (busy[sandbox.key] || (sandbox.host && !validHost(sandbox.host))) {
            return;
        }
        busy = setEntry(busy, sandbox.key, state);
        actionErrors = setEntry(actionErrors, sandbox.key, undefined);
        const command = sbxCommand(sandbox.host, args + " " + shellQuote(sandbox.name), seconds);
        runner.run(command, (exitCode, stdout, stderr) => {
            busy = setEntry(busy, sandbox.key, undefined);
            if (exitCode !== 0) {
                const reason = exitCode === 124 ? i18n("timed out") : (stderr.trim().split("\n").pop() || i18n("exit code %1", exitCode));
                actionErrors = setEntry(actionErrors, sandbox.key, reason);
            }
            refreshHost(sandbox.host);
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

    // The SSH host the code editor connects to. A sandbox on another computer
    // has no SSH host of its own, so one is looked for in ~/.ssh/config (see
    // findSandboxHosts); without one, the editor opens the workspace folder on
    // that computer instead.
    function editorHost(sandbox) {
        if (!sandbox.host) {
            return sandbox.name + ".sbx";
        }
        return sandboxSshHost(sandbox) || sandbox.host;
    }

    // Host aliases from ~/.ssh/config, each with what `ssh -G` says it resolves to:
    // [{ alias, hostname, proxyjump, proxycommand }].
    property var sshAliases: []

    // Lists every plain Host alias in ~/.ssh/config and the files it includes, and
    // runs `ssh -G` on each. That only reads the config; it connects nowhere.
    function findSandboxHosts() {
        const script = 'cd "$HOME/.ssh" 2>/dev/null || exit 0; set -- config; ' + 'for p in $(awk \'tolower($1)=="include"{for(i=2;i<=NF;i++)print $i}\' config 2>/dev/null); do ' + 'p=${p#\\"}; p=${p%\\"}; case $p in "~/"*) p="$HOME/${p#??}";; esac; ' + 'for f in $p; do [ -f "$f" ] && set -- "$@" "$f"; done; done; ' + 'for a in $(awk \'tolower($1)=="host"{for(i=2;i<=NF;i++)print $i}\' "$@" 2>/dev/null | grep -E \'^[A-Za-z0-9_][A-Za-z0-9._@:-]*$\' | sort -u); do ' + 'ssh -G -- "$a" 2>/dev/null | awk -v a="$a" \'{k=tolower($1)} k=="hostname"||k=="proxyjump"||k=="proxycommand"{$1=""; print a "\\t" k "\\t" substr($0,2)}\'; done';
        runner.run(pathPrefix + "sh -c " + shellQuote(script), (exitCode, stdout) => {
            const byAlias = {};
            for (const line of stdout.split("\n")) {
                const [alias, key, value] = line.split("\t");
                if (alias && key) {
                    byAlias[alias] = Object.assign(byAlias[alias] || {
                        alias: alias
                    }, {
                        [key]: value || ""
                    });
                }
            }
            sshAliases = Object.values(byAlias);
        });
    }

    // An alias that reaches this sandbox through its computer: a ProxyCommand that
    // runs `sbx ssh proxy NAME.sbx` over ssh to that computer. (A ProxyJump can't:
    // sandboxes have no network SSH port, only the sbx daemon's local socket.)
    function sandboxSshHost(sandbox) {
        const remote = sandbox.host.replace(/^.*@/, "");
        const target = sandbox.name + ".sbx";
        const words = text => String(text || "").split(/[\s"']+/).map(word => word.replace(/^.*@/, ""));
        // Two names for the same computer, e.g. aliases with the same HostName.
        const address = name => (sshAliases.find(entry => entry.alias === name) || {}).hostname || name;
        const isRemote = name => name === remote || address(name) === address(remote);
        const found = sshAliases.find(entry => {
            const proxy = words(entry.proxycommand);
            return proxy.includes("proxy") && proxy.includes(target) && proxy.some(isRemote);
        });
        return found ? found.alias : "";
    }

    function openInEditor(sandbox) {
        const host = editorHost(sandbox);
        if (!validHost(host)) {
            actionErrors = setEntry(actionErrors, sandbox.key, i18n("\"%1\" is not a valid SSH host name", host));
            return;
        }
        const values = {
            host: host,
            name: sandbox.name,
            // VS Code opens a remote path with a dot in its last part (such as
            // "example.github.io") as a file, unless it ends with a slash.
            path: sandbox.workspace.replace(/\/*$/, "/")
        };
        const editor = editorCommand.replace(/\{(host|name|path)\}/g, (match, key) => shellQuote(values[key]));
        const command = pathPrefix + "setsid -f sh -c " + shellQuote(editor) + " >/dev/null 2>&1";
        runner.run(command, () => {});
    }

    // Opens an interactive shell in the sandbox's workspace, in a terminal window.
    // Uses the terminal chosen in System Settings unless one is configured.
    // On another computer the same command runs there over `ssh -t`, which may ask
    // for a passphrase or host key in the terminal like any SSH login.
    function openTerminal(sandbox) {
        if (sandbox.host && !validHost(sandbox.host)) {
            return;
        }
        const args = " exec -it" + (sandbox.workspace ? " -w " + shellQuote(sandbox.workspace) : "") + " " + shellQuote(sandbox.name) + " sh -c " + shellQuote("command -v bash >/dev/null && exec bash || exec sh");
        launchTerminal(sandbox.host ? "ssh -t -- " + shellQuote(sandbox.host) + " " + shellQuote("sh -c " + shellQuote(remotePathPrefix + shellQuote(remoteSbx) + args)) : sbx + args);
    }

    // A login shell on another computer.
    function openHostTerminal(host) {
        if (validHost(host)) {
            launchTerminal("ssh -- " + shellQuote(host));
        }
    }

    // Runs `shell` in the terminal set in the widget's settings, or the desktop's own.
    function launchTerminal(shell) {
        const custom = Plasmoid.configuration.terminalCommand.trim();
        const command = custom ? pathPrefix + "setsid -f " + custom + " " + shell + " >/dev/null 2>&1" : pathPrefix + "t=$(kreadconfig6 --file kdeglobals --group General --key TerminalApplication 2>/dev/null); " + "setsid -f ${t:-konsole} -e " + shell + " >/dev/null 2>&1";
        runner.run(command, () => {});
    }

    onDetailsVisibleChanged: {
        if (detailsVisible) {
            checkEditorSupport();
            if (hasRemoteHosts) {
                findSandboxHosts();
            }
            // Retry failed lookups each time the popup is opened.
            const kept = {};
            for (const id in allocations) {
                if (!allocations[id].failed) {
                    kept[id] = allocations[id];
                }
            }
            allocations = kept;
            refreshStale();
        }
    }

    // How long a check counts as recent when the popup opens.
    readonly property int freshMs: 10000

    // Checks again each computer not heard from in the last few seconds. The others
    // keep their listing, and only need their allocation looked up.
    function refreshStale() {
        const recent = Date.now() - freshMs;
        for (const host of hosts) {
            const state = hostStates[host];
            if (!state || state.errorText || state.checkedAt < recent) {
                refreshHost(host);
            } else if (Plasmoid.configuration.showResources) {
                state.sandboxes.filter(s => s.status === "running" && !allocations[s.key]).forEach(queryResources);
            }
        }
    }
    onSbxChanged: {
        if (showLocal) {
            refreshHost("");
        }
    }
    onRemoteSbxChanged: remoteHosts.forEach(refreshHost)
    onSshOptionsChanged: remoteHosts.forEach(refreshHost)

    // This computer and other computers are checked on their own schedules.
    Timer {
        interval: Math.max(5, Plasmoid.configuration.pollSeconds) * 1000
        running: root.showLocal
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshHost("")
    }
    Timer {
        // qmllint disable missing-property
        interval: Math.max(10, Plasmoid.configuration.remotePollSeconds) * 1000
        // qmllint enable missing-property
        running: root.hasRemoteHosts
        repeat: true
        triggeredOnStart: true
        onTriggered: root.remoteHosts.forEach(root.refreshHost)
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

.pragma library

// Code editors that can open a folder over SSH from the command line, in the
// order "Automatic" tries them. programs: the names the editor's command can
// have (Arch, for one, ships VS Code as code-oss and Zed as zeditor). desktop:
// matches its desktop file, to prefer the one set as the default text editor.
var list = [
    {
        name: "VS Code",
        programs: ["code", "code-oss"],
        args: "--remote ssh-remote+{host} {path}",
        desktop: /^(code|code-oss|visual-studio-code)[.-]/
    },
    {
        name: "VSCodium",
        programs: ["codium"],
        args: "--remote ssh-remote+{host} {path}",
        desktop: /codium/
    },
    {
        name: "Cursor",
        programs: ["cursor"],
        args: "--remote ssh-remote+{host} {path}",
        desktop: /cursor/
    },
    {
        name: "Windsurf",
        programs: ["windsurf"],
        args: "--remote ssh-remote+{host} {path}",
        desktop: /windsurf/
    },
    {
        name: "Zed",
        programs: ["zed", "zeditor"],
        args: "ssh://{host}{path}",
        desktop: /zed/i
    }
];

// Adds the folders the widget's other commands look in to PATH, for the rest
// of a shell script.
var pathSetup = 'PATH="$PATH:$HOME/.local/bin:/usr/local/bin:/home/linuxbrew/.linuxbrew/bin"; ';

// Shell commands that print the default text editor's desktop file, then
// each editor program found on PATH.
function detectScript() {
    var programs = [];
    list.forEach(function (editor) {
        programs = programs.concat(editor.programs);
    });
    return pathSetup + "xdg-mime query default text/plain 2>/dev/null | sed 's/^/default /'; " + "for p in " + programs.join(" ") + "; do command -v \"$p\" >/dev/null 2>&1 && echo \"have $p\"; done; ";
}

// The command for an editor: with the first of its programs that is installed,
// or its usual one when none is.
function commandFor(editor, installed) {
    var program = editor.programs.filter(function (p) {
        return installed.indexOf(p) >= 0;
    })[0] || editor.programs[0];
    return program + " " + editor.args;
}

// Reads detectScript's output. Returns the programs found, the names of the
// editors installed, and the command "Automatic" uses: the default text editor
// if it is one of these, otherwise the first installed; "" if none is.
function detect(output) {
    var installed = [];
    var defaultFile = "";
    String(output || "").split("\n").forEach(function (line) {
        if (line.indexOf("have ") === 0) {
            installed.push(line.slice(5).trim());
        } else if (line.indexOf("default ") === 0) {
            defaultFile = line.slice(8).trim();
        }
    });
    var found = list.filter(function (editor) {
        return editor.programs.some(function (p) {
            return installed.indexOf(p) >= 0;
        });
    });
    var preferred = found.filter(function (editor) {
        return defaultFile !== "" && editor.desktop.test(defaultFile);
    })[0] || found[0];
    return {
        installed: installed,
        names: found.map(function (editor) {
            return editor.name;
        }),
        name: preferred ? preferred.name : "",
        command: preferred ? commandFor(preferred, installed) : ""
    };
}

// The editor whose command this is, with any of its programs; null if none.
function matching(command) {
    var text = String(command || "").trim();
    return list.filter(function (editor) {
        return editor.programs.some(function (p) {
            return text === p + " " + editor.args;
        });
    })[0] || null;
}

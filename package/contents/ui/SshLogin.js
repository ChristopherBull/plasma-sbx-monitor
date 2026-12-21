.pragma library

// Works out why an SSH login was refused, and what would fix it.

// A shell script, run as `sh -c SCRIPT sh HOST`, that prints what this computer knows
// about the login, one "word value" per line:
//   agent ok|none|off    whether an SSH agent answers, or the config turns it off
//   socket PATH          the agent's socket
//   inagent N            how many keys the agent holds
//   loaded|open|locked PATH   each private key the host (or a jump host) would use:
//                        in the agent, without a passphrase, or needing one
// It connects nowhere and asks for nothing.
var diagnoseScript = `
settings() { ssh -G -- "$1" 2>/dev/null; }
value() { sed -n "s/^$1 //p"; }
agent=$(settings "$1" | value identityagent | head -n 1)
case $agent in
    ""|SSH_AUTH_SOCK) sock=$SSH_AUTH_SOCK ;;
    none) sock= ;;
    "$"*) sock=$(printenv "\${agent#?}") ;;
    *) sock=$agent ;;
esac
inagent=$(SSH_AUTH_SOCK=$sock timeout 5 ssh-add -l 2>/dev/null)
code=$?
if [ "$agent" = none ]; then echo "agent off"
elif [ "$code" -le 1 ]; then echo "agent ok"
else echo "agent none"
fi
echo "socket $sock"
echo "inagent $(printf "%s\\n" "$inagent" | grep -c SHA256:)"
{
    settings "$1" | value identityfile
    for jump in $(settings "$1" | value proxyjump | tr , "\\n" | sed "s|^ssh://||; s/^.*@//; s/:[0-9]*$//"); do
        settings "$jump" | value identityfile
    done
} | awk "!seen[\\$0]++" | while read -r key; do
    case $key in
        "~/"*|"%d/"*) key=$HOME/\${key#*/} ;;
    esac
    grep -qs "PRIVATE KEY" "$key" || continue
    print=$(ssh-keygen -lf "$key" 2>/dev/null | cut -d " " -f 2)
    if [ -n "$print" ] && printf "%s\\n" "$inagent" | grep -qF "$print"; then echo "loaded $key"
    elif ssh-keygen -y -P "" -f "$key" >/dev/null 2>&1; then echo "open $key"
    else echo "locked $key"
    fi
done`;

// Turns the script's output into { state, socket, keys }, where keys are the locked
// ones and state is:
//   locked    a key needs its passphrase, and an agent is there to hold it
//   noAgent   a key needs its passphrase, but no agent is running
//   agentOff  the same, but the SSH config turns the agent off for this host
//   noKey     there is no key to log in with
//   refused   the keys are ready, but the other computer does not accept them
function parse(stdout) {
    const found = {
        agent: "none",
        socket: "",
        inagent: "0"
    };
    const keys = {
        loaded: [],
        open: [],
        locked: []
    };
    for (const line of stdout.split("\n")) {
        const space = line.indexOf(" ");
        const word = line.slice(0, space);
        const value = line.slice(space + 1);
        if (keys[word]) {
            keys[word].push(value);
        } else if (word in found) {
            found[word] = value;
        }
    }
    let state = "refused";
    if (keys.locked.length > 0) {
        state = found.agent === "ok" ? "locked" : found.agent === "off" ? "agentOff" : "noAgent";
    } else if (keys.loaded.length + keys.open.length === 0 && Number(found.inagent) === 0) {
        state = "noKey";
    }
    return {
        state: state,
        socket: found.socket,
        keys: keys.locked
    };
}

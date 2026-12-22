# Plasma SBX Monitor

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="package/contents/icons/whale-sandbox-dark.svg">
    <img src="package/contents/icons/whale-sandbox-light.svg" width="128" alt="The project's logo: a whale surfacing through the sand in a sandbox">
  </picture>
</p>

A KDE Plasma 6 panel widget for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`). It shows how many are running, and each one's CPUs, memory and ports. It can also watch sandboxes on other computers that you can log in to with an SSH key.

- **Panel:** an icon with the number of running sandboxes, or a text strip such as `SBX 2`. It dims when nothing is running, or can hide itself. There are two whale icons, each in full colour, in your colour scheme's colours, or monochrome.
- **Popup:** each sandbox's status, CPUs, memory, published ports, agent and workspace.
- **Ports:** click a published port to open it in your browser. With more than three, **More** lists them all.
- **Actions:** start, stop, open in your code editor (VS Code, Cursor, Zed and others, or your own command), open a terminal, or remove each sandbox (see [Actions](#actions)).
- **Other computers:** also list sandboxes on other machines you reach over SSH, grouped by computer (see [Sandboxes on other computers](#sandboxes-on-other-computers)).
- **Sort and filter:** sort by recently used, name, newest or oldest, with running sandboxes first. Filter to show only running or only stopped sandboxes. The popup says how many are hidden, with **Show all** to clear the filter. Both settings are remembered.
- **Low overhead:** one `sbx ls --json` every 30 seconds (60 for other computers, both adjustable), and it only redraws when something changes.

![The widget's popup with sandboxes grouped by computer: this computer, build-server and gpu-box. Above it, the panel strip reads SBX 2, build-server 1, gpu-box 1](docs/screenshot.png)

Each panel style, on light and dark panels:

![Each panel style on a Breeze Light and a Breeze Dark panel: the sandbox and pulse whales in colour and in monochrome, each with a count of 2, and the SBX 2 text strip](design/previews/panel-icons.svg)

See [design](design/README.md) for the logos at every size.

## Requirements

- KDE Plasma 6
- The `sbx` CLI, installed and signed in

## Install

Download the `.plasmoid` file from the [latest release](https://github.com/ChristopherBull/plasma-sbx-monitor/releases/latest) and install it:

```bash
kpackagetool6 -t Plasma/Applet -i sbx-monitor-*.plasmoid
```

Or install from a clone of the repository:

```bash
git clone https://github.com/ChristopherBull/plasma-sbx-monitor.git
cd plasma-sbx-monitor
kpackagetool6 -t Plasma/Applet -i package
```

Then right-click the panel, choose **Add or Manage Widgets…**, and add **Docker Sandboxes**.

To update, download the new file (or pull the latest changes) and run the same command with `-u` instead of `-i`. If the old version is still showing, restart Plasma:

```bash
systemctl --user restart plasma-plasmashell
```

To uninstall:

```bash
kpackagetool6 -t Plasma/Applet -r net.chrisbull.sbxmonitor
```

## Settings

| Page | Setting | Default | Notes |
| --- | --- | --- | --- |
| Appearance | Panel shows | Icon with running count | Or a text strip, `SBX n`. Vertical panels always use the icon |
| Appearance | Icon | Whale in a sandbox | Or Whale with a pulse, or the Docker folder from your icon theme (monochrome only) |
| Appearance | Icon colours | Full colour, light or dark to suit the panel | Or full colour light, full colour dark, your colour scheme's colours, or monochrome in the panel's text colour |
| Appearance | Count colour | Off | Text strip only. Off uses the colour scheme's "positive" colour |
| Appearance | Strip counts | All computers together | With SSH hosts set up: or this computer plus other computers together (`SBX 1 SSH 2`), each computer (`SBX 1 build-server 2`), or only the computers you tick |
| Appearance | When idle | Off | Hides the widget when no sandboxes are running. It reappears in panel edit mode |
| Sandboxes | This computer | On | Show sandboxes on this computer |
| Sandboxes | Refresh every | 30 seconds | Minimum 5. Opening the popup also checks, unless the last check was in the past 10 seconds |
| Sandboxes | CPU and memory | On | See below |
| Other computers | SSH hosts | None | SSH hosts to check. Add them by hand, or find them in `~/.ssh/config`; only ticked hosts are checked |
| Other computers | Check every | 60 seconds | Minimum 10 |
| Other computers | sbx program | `sbx` | Use a full path if a host cannot find it |
| Other computers | Connections | Keep open | Reuses one SSH connection per host between checks |
| Programs | sbx program | `sbx` | Use a full path if Plasma cannot find it |
| Programs | Code editor | Automatic | Your default text editor if it is VS Code, VSCodium, Cursor, Windsurf or Zed, otherwise the first of those installed. Or pick one, or Custom. Picking one fills in the command below |
| Programs | Code editor command | Empty (Automatic) | `{host}` becomes `NAME.sbx`, `{name}` the sandbox name and `{path}` its workspace, ending in `/` |
| Programs | Terminal command | Empty | Empty uses the terminal chosen in System Settings, run as `TERMINAL -e`. Otherwise give a command that the shell command is appended to, such as `kitty` or `gnome-terminal --` |

## Actions

| Button | Available when | Runs |
| --- | --- | --- |
| Start | Stopped | `sbx run --detach --name NAME` |
| Stop | Running | `sbx stop NAME` |
| Open in code editor | Running, and SSH set up if the command uses `{host}` | The code editor command, e.g. `code --remote ssh-remote+NAME.sbx WORKSPACE/` |
| Terminal | Running | `sbx exec -it -w WORKSPACE NAME bash` in a new terminal window, through `ssh -t HOST` on other computers |
| Remove (⋯ menu) | Stopped, after confirming | `sbx rm --force NAME` |

Buttons that don't apply are greyed out, and their tooltip says why.

Open in code editor needs the editor's command on your `PATH` (and for VS Code, the [Remote - SSH](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-ssh) extension), and SSH access to sandboxes, which you set up once with:

```bash
sbx setup ssh
```

## Sandboxes on other computers

The widget can list sandboxes on other machines, such as an always-on dev server, by running `sbx ls --json` there over SSH. Nothing needs installing on the other machine and no ports need opening.

1. Make sure `ssh HOST` logs you in without any prompt: a key loaded in your SSH agent (or one without a passphrase), and the host's key already in `~/.ssh/known_hosts`. The widget never answers prompts; it reports that it couldn't log in instead.
2. In the widget's settings, on the **Other computers** page, add the host (the name you use with `ssh`, including aliases from `~/.ssh/config`), or press **Find hosts in ~/.ssh/config** and tick the ones to check.

**Terminal** opens a shell in a sandbox on another computer through `ssh -t`. **Open in code editor** opens the sandbox in your editor through an SSH host from your `~/.ssh/config` that reaches it: one whose ProxyCommand runs `sbx ssh proxy NAME.sbx` over SSH on that computer. (ProxyJump can't reach a sandbox: sandboxes have no SSH port, only the sbx daemon's local socket.) Without one, it opens the workspace folder on that computer instead. The terminal button by each computer's heading opens an SSH session on that computer. Start, stop and remove run the same `sbx` commands on that computer over SSH. Ports on other computers can't be opened from the widget yet.

An entry like this one, for sandbox `my-sandbox` on `dev-server`, is found automatically:

```text
Host dev-sandbox
    User _default_user_
    ProxyCommand ssh -T dev-server "sbx ssh proxy my-sandbox.sbx"
    IdentityAgent none
    IdentitiesOnly yes
    HostKeyAlias my-sandbox.sbx
    UserKnownHostsFile ~/.ssh/known_hosts.dev-sbx
```

If a computer refuses the login, for example because your SSH key is locked after a restart, the popup says why and offers a fix, such as an **Unlock…** button. See [Fixing SSH logins](docs/ssh-keys.md) for each case, and for unlocking your key at login.

To limit what the widget can do on each host, see [Securing remote hosts](docs/remote-hosts.md).

## How allocation is read

`sbx ls --json` doesn't include CPU or memory, so while the popup is open the widget asks each running sandbox directly. Because `sbx exec` starts a stopped sandbox, one that stops at just the wrong moment could be restarted. Turn off **CPU and memory** to avoid this. Memory shows slightly less than was allocated.

## If sbx is not found

If the widget can't find or run `sbx`, its icon shows an error emblem and the popup links to Docker's installation guide and the widget's settings. Plasma doesn't always see `PATH` changes made in your shell config, so setting a full path in **sbx program** usually fixes it.

## Development

See [DEVELOPMENT.md](DEVELOPMENT.md) for working on the widget, testing without real sandboxes, and packaging.

## Licence

MIT. See [LICENSE](LICENSE).

This is an unofficial project, not affiliated with or endorsed by Docker or KDE.

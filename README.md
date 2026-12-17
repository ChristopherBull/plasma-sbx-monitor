# Plasma SBX Monitor

A lightweight KDE Plasma 6 widget showing how many [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`) are running.

- **Panel:** an icon with a count of running sandboxes, or a summary strip such as `SBX 2`. It dims when nothing is running, or can be hidden completely.
- **Popup:** each sandbox's status, allocated CPUs and memory, published ports, agent and workspace.
- **Actions:** a joined Start | Stop control, open in VS Code, open a terminal, and a ⋯ menu with Remove, per sandbox. Buttons that don't apply are greyed out, and their tooltip says why.
- **Auto height:** the popup's height fits the list, then scrolls. Its width can still be dragged.
- **Low overhead:** one `sbx ls --json` every 30 seconds by default, no animations, and no redraw unless something changes.

![The widget's popup, listing two running sandboxes and one stopped one](docs/screenshot.png)

## Requirements

- KDE Plasma 6
- The `sbx` CLI, installed and signed in

## Install

```bash
git clone https://github.com/ChristopherBull/plasma-sbx-monitor.git
cd plasma-sbx-monitor
kpackagetool6 -t Plasma/Applet -i package
```

Then right-click the panel, choose **Add or Manage Widgets…**, and add **Docker Sandboxes**.

To update, pull the latest changes and run the same command with `-u` instead of `-i`. If the old version is still showing, restart Plasma:

```bash
systemctl --user restart plasma-plasmashell
```

To uninstall:

```bash
kpackagetool6 -t Plasma/Applet -r net.chrisbull.sbxmonitor
```

## Settings

| Setting | Default | Notes |
|---|---|---|
| Check every (seconds) | 30 | Minimum 5 |
| Look up CPU and memory allocation | On | See below |
| Panel style | Icon and count | Or a summary strip. Vertical panels always use the icon |
| Strip: custom colour for a running count | Off | Off uses the colour scheme's "positive" colour |
| Hide when nothing is running | Off | The widget reappears in panel edit mode |
| sbx command | `sbx` | Use a full path if Plasma cannot find it |
| Terminal | Empty | Empty uses the terminal chosen in System Settings, run as `TERMINAL -e`. Otherwise give a command that the shell command is appended to, such as `kitty` or `gnome-terminal --` |

## Actions

| Button | Available when | Runs |
|---|---|---|
| Start | Stopped | `sbx run --detach --name NAME` |
| Stop | Running | `sbx stop NAME` |
| Open in VS Code | Running, and SSH set up | `code --remote ssh-remote+NAME.sbx WORKSPACE` |
| Terminal | Running | `sbx exec -it -w WORKSPACE NAME bash` in a new terminal window |
| Remove (⋯ menu) | Stopped, after confirming | `sbx rm --force NAME` |

Start and Stop share one control. The segment for the current state is filled in: green for Start while running, dark and sunken for Stop while stopped. The other segment is the action you can take. Remove is in the ⋯ menu, which has room for more actions later, and needs the sandbox stopped first.

Open in VS Code needs the [Remote - SSH](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-ssh) extension, the `code` command on your `PATH`, and SSH access to sandboxes, which you set up once with:

```bash
sbx setup ssh
```

## How allocation is read

`sbx ls --json` does not report CPU or memory, so the widget runs a short `sbx exec` inside each running sandbox. It does this only while the details are on screen, and normally once per sandbox run.

`sbx exec` starts a stopped sandbox, so the widget only calls it immediately after a listing reports the sandbox as running. A sandbox that stops in that brief gap could be restarted. Turn the lookup off in the settings to rule this out.

The memory shown is what the sandbox's kernel reports, which is slightly below the amount allocated.

## If sbx is not found

If the widget can't find or run `sbx`, its icon gets an error emblem and the popup explains how to fix it, with links to Docker's installation guide and the widget's settings. Plasma may not see `PATH` changes made in your shell's own config, so a full path in **sbx command** often fixes it. To see this state, set **sbx command** to something that doesn't exist, such as `sbx-missing`.

## Trying it without real sandboxes

`tools/demo-sbx` is a stand-in for `sbx` that reports three made-up sandboxes. Set the widget's **sbx command** setting to its full path, for example `/home/you/plasma-sbx-monitor/tools/demo-sbx`, to see the widget populated. Clear the setting to go back to the real `sbx`.

## Build a `.plasmoid` file

```bash
cd package
zip -r ../sbx-monitor.plasmoid .
```

## Licence

MIT. See [LICENSE](LICENSE).

This is an unofficial project, not affiliated with or endorsed by Docker or KDE.

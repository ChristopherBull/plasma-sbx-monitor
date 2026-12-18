# Plasma SBX Monitor

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="package/contents/icons/whale-sandbox-dark.svg">
    <img src="package/contents/icons/whale-sandbox-light.svg" width="128" alt="The project's logo: a whale surfacing through the sand in a sandbox">
  </picture>
</p>

A lightweight KDE Plasma 6 widget showing how many [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`) are running.

- **Panel:** an icon with a count of running sandboxes, or a summary strip such as `SBX 2`. It dims when nothing is running, or can be hidden completely. Pick from two whale icons, in full colour (light, dark, or to suit your panel), in your colour scheme's colours, or monochrome to match other panel icons.
- **Popup:** each sandbox's status, allocated CPUs and memory, published ports, agent and workspace.
- **Sort and filter:** buttons in the popup's header sort by recently used (the default), name, or newest or oldest first, with running sandboxes first unless you untick it. A filter shows only running or only stopped sandboxes. While it's on, the filter button is highlighted and the popup says how many are hidden, with **Show all** to clear it. Both choices are remembered.
- **Actions:** a joined Start | Stop control, open in VS Code, open a terminal, and a ⋯ menu with Remove, per sandbox. Buttons that don't apply are greyed out, and their tooltip says why.
- **Auto height:** the popup's height fits the list, then scrolls. Its width can still be dragged.
- **Low overhead:** one `sbx ls --json` every 30 seconds by default, no animations, and no redraw unless something changes.

![The widget's popup, listing two running sandboxes and one stopped one](docs/screenshot.png)

The panel icon can be changed to suit your theme. The same count, shown with each icon choice on light and dark panels:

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

Settings are grouped into three sections.

| Section | Setting | Default | Notes |
| --- | --- | --- | --- |
| Panel appearance | Panel shows | Icon with running count | Or a text strip, `SBX n`. Vertical panels always use the icon |
| Panel appearance | Icon | Whale in a sandbox | Or Whale with a pulse, or the Docker folder from your icon theme (monochrome only). Used by the icon style and on vertical panels |
| Panel appearance | Icon colours | Full colour, light or dark to suit the panel | Or full colour light, full colour dark, your colour scheme's colours, or monochrome in the panel's text colour |
| Panel appearance | Count colour | Off | Text strip only. Off uses the colour scheme's "positive" colour |
| Panel appearance | When idle | Off | Hides the widget when no sandboxes are running. It reappears in panel edit mode |
| Sandbox information | Refresh every | 30 seconds | Minimum 5 |
| Sandbox information | CPU and memory | On | See below |
| Programs | sbx program | `sbx` | Use a full path if Plasma cannot find it |
| Programs | Terminal command | Empty | Empty uses the terminal chosen in System Settings, run as `TERMINAL -e`. Otherwise give a command that the shell command is appended to, such as `kitty` or `gnome-terminal --` |

## Actions

| Button | Available when | Runs |
| --- | --- | --- |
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

`sbx ls --json` doesn't report CPU or memory, so the widget asks each running sandbox briefly, only while the popup is open. `sbx exec` starts a stopped sandbox, so in a rare race a sandbox that has just stopped could be restarted; turn **CPU and memory** off to rule this out. The memory shown is slightly below the amount allocated.

## If sbx is not found

If the widget can't find or run `sbx`, its icon gets an error emblem and the popup explains how to fix it, with links to Docker's installation guide and the widget's settings. Plasma may not see `PATH` changes made in your shell's own config, so a full path in **sbx program** often fixes it.

## Development

See [DEVELOPMENT.md](DEVELOPMENT.md) for working on the widget, testing without real sandboxes, and packaging.

## Licence

MIT. See [LICENSE](LICENSE).

This is an unofficial project, not affiliated with or endorsed by Docker or KDE.

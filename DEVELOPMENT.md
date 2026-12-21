# Development

Notes for working on the widget. For installing and using it, see the [README](README.md).

## Layout

| Path | What it is |
| --- | --- |
| `package/metadata.json` | Widget id (`net.chrisbull.sbxmonitor`), name and version |
| `package/contents/ui/main.qml` | State, polling, and every `sbx` command |
| `package/contents/ui/CompactRepresentation.qml` | Panel icon and summary strip |
| `package/contents/ui/PanelIcon.qml` | Panel icon: picks the design and its light, dark or monochrome version |
| `package/contents/ui/StripPill.qml` | Summary strip, shared by the panel and the settings preview |
| `package/contents/ui/FullRepresentation.qml` | Popup: sandbox cards and actions |
| `package/contents/config/config.qml` | Settings pages: Appearance, Sandboxes, Other computers, Programs |
| `package/contents/ui/config*.qml` | One file per settings page. Appearance previews each panel style |
| `package/contents/ui/Editors.js` | Supported code editors, and finding which are installed |
| `package/contents/ui/SshLogin.js` | Works out why an SSH login was refused |
| `package/contents/ui/ConfigPage.qml` | Base for the settings pages: declares every setting, as Plasma expects |
| `package/contents/config/main.xml` | Settings and their defaults |
| `package/contents/icons/` | Bundled icons: each design in light, dark, theme and monochrome (`-symbolic`) versions |
| `tools/demo-sbx` | Fake `sbx` for testing and screenshots |
| `docs/screenshot.png` | README screenshot |
| `design/` | Logos and previews at each size. See [design/README.md](design/README.md) |
| `tools/make-design-previews.py` | Redraws `design/previews` from the bundled icons |

Changing the widget id makes Plasma treat it as a new widget, so leave it alone.

## Edit, install, repeat

From the repository root:

```bash
kpackagetool6 -t Plasma/Applet -u package && systemctl --user restart plasma-plasmashell
```

Use `-i` instead of `-u` the first time. To see QML errors and `console.log` output:

```bash
journalctl --user -f -u plasma-plasmashell
```

## Testing without real sandboxes

`tools/demo-sbx` stands in for `sbx` and reports three made-up sandboxes, two running and one stopped. Set the widget's **sbx program** setting to its full path, for example `/home/you/plasma-sbx-monitor/tools/demo-sbx`. Start, Stop and Remove pause for two seconds and change nothing. Clear the setting to go back to the real `sbx`.

To try other computers without a second machine, set **sbx on other computers** to the full path of `tools/demo-sbx` and add SSH hosts that point at your own machine (it needs `sshd` running and key login to your own account). Over SSH, the script picks its sandboxes from the loopback address it was reached on: `127.0.0.3` gives a GPU machine and any other address a build server. Set `DEMO_SBX_SET` to `local`, `server` or `gpu` to choose by hand.

```text
Host build-server
    HostName 127.0.0.2
    HostKeyAlias localhost
    StrictHostKeyChecking accept-new
Host gpu-box
    HostName 127.0.0.3
    HostKeyAlias localhost
    StrictHostKeyChecking accept-new
```

To see the "SSH key locked" state, use a key with a passphrase and run `ssh-add -D`, which makes your SSH agent forget its keys. Then run `pkill -f 'sbx-monitor-.*mux'` to close the widget's open SSH connections, which would otherwise keep working, and press **Refresh** in the popup.

To see the "sbx not found" state, set **sbx program** to something that doesn't exist, such as `sbx-missing`.

## How allocation is read

`main.qml` runs `nproc` and reads `/proc/meminfo` with `sbx exec` inside each running sandbox, normally once per sandbox run. To avoid starting a stopped sandbox, it only calls `sbx exec` straight after a listing reports the sandbox as running. Memory is what the sandbox's kernel reports. See also the [README](README.md#how-allocation-is-read).

## Plasma gotchas

- **Never bind `Plasmoid.status`.** Plasma sets it to `RequiresAttention` while the popup is open and restores the old value afterwards, which breaks any binding. `main.qml` sets it imperatively in `applyStatus()`.
- **Popup size is saved on every close.** Plasma then restores that size and ignores `Layout.preferredHeight`. The popup pins its minimum and maximum height to its content to keep auto height working.
- **Commands run through the Plasma5Support `executable` data source**, which has no Plasma 6 replacement. Each one is wrapped in `timeout`; exit codes 126 and 127 mean `sbx` isn't executable or wasn't found.
- **Disabled buttons don't show tooltips.** Action buttons keep `enabled` on and use their own `available` flag, with a `HoverHandler` for the tooltip.
- **Radio buttons in menus need an action group.** A checkable `PlasmaExtras.MenuItem` draws a tick. For radio buttons, give it a `PlasmaCore.Action` in a `PlasmaCore.ActionGroup`, as the sort and filter menus do.
- **Cards don't reorder under the pointer.** The popup sorts when it opens, and after a listing only while the pointer is outside it. The filter applies straight away.
- **Commands on other computers are quoted twice.** `sbxCommand()` in `main.qml` quotes the remote command for the other computer's shell, runs it under `sh -c` there (the login shell may be fish), then quotes the whole thing again for this computer's shell.
- **No hard-coded colours.** Use `Kirigami.Theme` roles, with alpha, so the widget follows the colour scheme.

## Checks

CI runs on every pull request and on `main`. The QML checks only run when `package/` changes.

| Check | What it does |
| --- | --- |
| `qmllint` | Catches QML errors, unknown types and typos in property names, with the real KDE modules installed. Any warning fails. Unqualified-access warnings are off, because qmllint can't see Plasma's `i18n()` |
| `qmlformat` | Fails if a QML file isn't formatted. Fix with `qmlformat -i FILE` |
| `tools/check-metadata.py` | Checks `metadata.json`, and that `Version` went up if anything in `package/` changed |
| `cspell` | British English spelling in the Markdown files and in the widget's own text (its `i18n()` strings) |
| `markdownlint-cli2` | Markdown style. Line length isn't checked |

To run them locally (on Arch, `qmllint` and `qmlformat` are in `/usr/lib/qt6/bin`):

```bash
/usr/lib/qt6/bin/qmllint --unqualified disable --max-warnings 0 package/contents/ui/*.qml package/contents/config/*.qml
/usr/lib/qt6/bin/qmlformat -i package/contents/ui/*.qml package/contents/config/*.qml
python3 tools/check-metadata.py origin/main
npm ci
npx cspell "**/*.md" && python3 tools/extract-ui-text.py | npx cspell stdin
npx markdownlint-cli2 "**/*.md"
```

Add real words that cspell doesn't know, such as command names, to `words` in `cspell.json`.

## Releasing

Every change to `package/` must bump `Version` in `package/metadata.json` (CI checks this). When a new version reaches `main`, the release workflow tags it `vVERSION`, builds the `.plasmoid`, and publishes a GitHub release with notes from the merged pull requests. Changes outside `package/` don't trigger a release.

To retry a failed release, run the **Release** workflow by hand from the Actions tab.

To build the file locally, run `tools/build-plasmoid.sh`. It writes `dist/sbx-monitor-VERSION.plasmoid`.

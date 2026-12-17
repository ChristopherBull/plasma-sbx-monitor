# Development

Notes for working on the widget. For installing and using it, see the [README](README.md).

## Layout

| Path | What it is |
|---|---|
| `package/metadata.json` | Widget id (`net.chrisbull.sbxmonitor`), name and version |
| `package/contents/ui/main.qml` | State, polling, and every `sbx` command |
| `package/contents/ui/CompactRepresentation.qml` | Panel icon and summary strip |
| `package/contents/ui/FullRepresentation.qml` | Popup: sandbox cards and actions |
| `package/contents/ui/configGeneral.qml` | Settings page |
| `package/contents/config/main.xml` | Settings and their defaults |
| `tools/demo-sbx` | Fake `sbx` for testing and screenshots |
| `docs/screenshot.png` | README screenshot |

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

`tools/demo-sbx` stands in for `sbx` and reports three made-up sandboxes, two running and one stopped. Set the widget's **sbx command** setting to its full path, for example `/home/you/plasma-sbx-monitor/tools/demo-sbx`. Start, Stop and Remove pause for two seconds and change nothing. Clear the setting to go back to the real `sbx`.

To see the "sbx not found" state, set **sbx command** to something that doesn't exist, such as `sbx-missing`.

## How allocation is read

`sbx ls --json` reports no CPU or memory, so `main.qml` runs `nproc` and reads `/proc/meminfo` with `sbx exec` inside each running sandbox. It does this only while the popup is open, and normally once per sandbox run.

`sbx exec` starts a stopped sandbox, so it is only called immediately after a listing reports the sandbox as running. The memory shown is what the sandbox's kernel reports, which is slightly below the amount allocated.

## Plasma gotchas

- **Never bind `Plasmoid.status`.** Plasma sets it to `RequiresAttention` while the popup is open and restores the old value afterwards, which breaks any binding. `main.qml` sets it imperatively in `applyStatus()`.
- **Popup size is saved on every close.** Plasma then restores that size and ignores `Layout.preferredHeight`. The popup pins its minimum and maximum height to its content to keep auto height working.
- **Commands run through the Plasma5Support `executable` data source**, which has no Plasma 6 replacement. Each one is wrapped in `timeout`; exit codes 126 and 127 mean `sbx` isn't executable or wasn't found.
- **Disabled buttons don't show tooltips.** Action buttons keep `enabled` on and use their own `available` flag, with a `HoverHandler` for the tooltip.
- **No hard-coded colours.** Use `Kirigami.Theme` roles, with alpha, so the widget follows the colour scheme.

## Checking QML syntax

Without a Plasma session, `qmlformat` from PySide6 catches syntax errors:

```bash
python3 -m venv /tmp/qv && /tmp/qv/bin/pip install pyside6-essentials
/tmp/qv/bin/pyside6-qmlformat package/contents/ui/FullRepresentation.qml > /dev/null
```

## Releasing

Bump `Version` in `package/metadata.json`, then build a `.plasmoid` file:

```bash
cd package
zip -r ../sbx-monitor.plasmoid .
```

# Logo and panel icons

The widget has two icon designs, chosen in its settings:

- **Whale in a sandbox**, the default and the project's logo.
- **Whale with a pulse**.

Each comes in light and dark full colour, a version that takes its colours from the Plasma colour scheme, and a monochrome panel icon.

## Whale in a sandbox

![Whale in a sandbox at 128, 64, 32, 22 and 16 pixels in full colour, and at 32, 22 and 16 pixels in monochrome, on Breeze Light and Breeze Dark](previews/whale-sandbox-sizes.svg)

## Whale with a pulse

![Whale with a pulse at 128, 64, 32, 22 and 16 pixels in full colour, and at 32, 22 and 16 pixels in monochrome, on Breeze Light and Breeze Dark](previews/whale-pulse-sizes.svg)

## In the panel

The panel shows the chosen icon next to the number of running sandboxes, or a text strip instead.

![Each panel style on a Breeze Light and a Breeze Dark panel: both designs in colour and in monochrome, each with a count of 2, and the SBX 2 text strip](previews/panel-icons.svg)

## Choices in the settings

| Setting | Options |
| --- | --- |
| Icon | Whale in a sandbox (default), Whale with a pulse, or the Docker folder from your icon theme (monochrome only) |
| Icon colours | Full colour, light or dark to suit the panel (default); full colour light; full colour dark; colours from your colour scheme; or monochrome |

"To suit the panel" uses the dark version on a dark panel and the light version on a light one. Monochrome is drawn in the panel's text colour, like Plasma's own panel icons.

## Files

| File | Use |
| --- | --- |
| `package/contents/icons/whale-DESIGN-light.svg` | Full colour, for light backgrounds |
| `package/contents/icons/whale-DESIGN-dark.svg` | Full colour, for dark backgrounds |
| `package/contents/icons/whale-DESIGN-theme.svg` | Colours from the Plasma colour scheme |
| `package/contents/icons/whale-DESIGN-symbolic.svg` | Monochrome, 16 by 16 grid, in Plasma's `ColorScheme-Text` colour |
| `design/logos/whale-DESIGN.svg` | Adaptive full colour, for use outside the widget |

`DESIGN` is `sandbox` or `pulse`.

The adaptive logos follow the system's light or dark mode in a web browser. In Plasma, they take their colours from the colour scheme through the `ColorScheme-Background`, `ColorScheme-Highlight` and `ColorScheme-PositiveText` classes, the same as the `-theme` icons.

Shown at their actual sizes, on this page's own background:

| | 128px | 64px | 32px | 22px | 16px |
| --- | --- | --- | --- | --- | --- |
| Sandbox | <img src="logos/whale-sandbox.svg" width="128" alt="Whale in a sandbox, 128 pixels"> | <img src="logos/whale-sandbox.svg" width="64" alt="Whale in a sandbox, 64 pixels"> | <img src="logos/whale-sandbox.svg" width="32" alt="Whale in a sandbox, 32 pixels"> | <img src="logos/whale-sandbox.svg" width="22" alt="Whale in a sandbox, 22 pixels"> | <img src="logos/whale-sandbox.svg" width="16" alt="Whale in a sandbox, 16 pixels"> |
| Pulse | <img src="logos/whale-pulse.svg" width="128" alt="Whale with a pulse, 128 pixels"> | <img src="logos/whale-pulse.svg" width="64" alt="Whale with a pulse, 64 pixels"> | <img src="logos/whale-pulse.svg" width="32" alt="Whale with a pulse, 32 pixels"> | <img src="logos/whale-pulse.svg" width="22" alt="Whale with a pulse, 22 pixels"> | <img src="logos/whale-pulse.svg" width="16" alt="Whale with a pulse, 16 pixels"> |

## Changing an icon

Edit the SVGs in `package/contents/icons`, then redraw the previews:

```bash
python3 tools/make-design-previews.py
```

Bump the widget's version in `package/metadata.json`, as for any change to the package.

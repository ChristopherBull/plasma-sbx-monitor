#!/usr/bin/env python3
"""Draw the preview images in design/previews from the icons in package/contents/icons.

Usage: tools/make-design-previews.py

Each preview is a single SVG with the icons copied in, on Breeze Light and
Breeze Dark backgrounds, so GitHub can show it from design/README.md. Run this
again after changing an icon. Standard library only.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ICONS = ROOT / "package" / "contents" / "icons"
OUT = ROOT / "design" / "previews"

# Breeze window and panel colours.
THEMES = {
    "light": {"name": "Breeze Light", "bg": "#eff0f1", "panel": "#eff0f1", "text": "#232629", "dim": "#707d8a", "positive": "#27ae60"},
    "dark": {"name": "Breeze Dark", "bg": "#202326", "panel": "#202326", "text": "#fcfcfc", "dim": "#a1a9b1", "positive": "#27ae60"},
}
DESIGNS = {"sandbox": "Whale in a sandbox", "pulse": "Whale with a pulse"}
HEADING = 'font-size="14" font-weight="bold"'
CAPTION = 'font-size="11" text-anchor="middle"'
SMALL = 'font-size="11"'
SMALL_BOLD = 'font-size="11" font-weight="bold"'
FONT = "font-family=\"'Noto Sans', 'Segoe UI', Helvetica, Arial, sans-serif\""


def inline(name, x, y, size, text_colour):
    """Return an icon as a nested <svg>, with its CSS classes turned into attributes.

    Several icons share one preview, so their <style> rules would clash.
    """
    src = (ICONS / f"{name}.svg").read_text(encoding="utf-8")
    css = " ".join(re.findall(r"<style[^>]*>(.*?)</style>", src, re.S))
    css = re.sub(r"@media[^{]*\{(?:[^{}]*\{[^}]*\})*[^}]*\}", "", css)
    rules = {cls: dict(p.split(":", 1) for p in body.split(";") if ":" in p) for cls, body in re.findall(r"\.([\w-]+)\{([^}]*)\}", css)}
    if "ColorScheme-Text" in rules:
        rules["ColorScheme-Text"]["color"] = text_colour
    body = re.sub(r"<style[^>]*>.*?</style>", "", src, flags=re.S)

    def attrs(m):
        props = rules.get(m.group(1), {})
        return " ".join(f'{k.strip()}="{v.strip()}"' for k, v in props.items())

    body = re.sub(r'class="([\w-]+)"', attrs, body)
    view_box = re.search(r'viewBox="([^"]+)"', body).group(1)
    inner = re.sub(r"(^<svg[^>]*>)|(</svg>\s*$)", "", body.strip())
    return f'<svg x="{x}" y="{y}" width="{size}" height="{size}" viewBox="{view_box}">{inner}</svg>'


def label(x, y, text, colour, style=""):
    """Text in the preview's font. style is extra SVG attributes, such as a size."""
    return f'<text x="{x}" y="{y}" fill="{colour}" {style} {FONT}>{text}</text>'


def document(width, height, parts):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">{"".join(parts)}</svg>\n'


def sizes_preview(design):
    """Full-colour sizes and the monochrome panel icon, on light and dark."""
    width, height = 700, 220
    parts = []
    for row, (key, t) in enumerate(THEMES.items()):
        y0 = row * height
        parts.append(f'<rect y="{y0}" width="{width}" height="{height}" fill="{t["bg"]}"/>')
        parts.append(label(24, y0 + 32, f'{t["name"]}: full colour ({key})', t["text"], HEADING))
        x = 24
        for size in (128, 64, 32, 22, 16):
            parts.append(inline(f"whale-{design}-{key}", x, y0 + 168 - size, size, t["text"]))
            parts.append(label(x + size / 2, y0 + 192, f"{size}px", t["dim"], CAPTION))
            x += size + 24
        parts.append(label(x + 16, y0 + 32, "Monochrome", t["text"], HEADING))
        x += 16
        for size in (32, 22, 16):
            parts.append(inline(f"whale-{design}-symbolic", x, y0 + 168 - size, size, t["text"]))
            parts.append(label(x + size / 2, y0 + 192, f"{size}px", t["dim"], CAPTION))
            x += size + 24
    return document(width, height * 2, parts)


def panel_preview():
    """Mock panels with each icon choice next to a running count, as in the widget."""
    choices = [
        ("whale-sandbox-{key}", "Sandbox, colour"),
        ("whale-pulse-{key}", "Pulse, colour"),
        ("whale-sandbox-symbolic", "Sandbox, monochrome"),
        ("whale-pulse-symbolic", "Pulse, monochrome"),
        (None, "Text strip"),
    ]
    cell, height = 150, 96
    width = cell * len(choices) + 24
    parts = []
    for row, (key, t) in enumerate(THEMES.items()):
        y0 = row * height
        parts.append(f'<rect y="{y0}" width="{width}" height="{height}" fill="{t["bg"]}"/>')
        for i, (icon, text) in enumerate(choices):
            x = 24 + i * cell
            parts.append(f'<rect x="{x}" y="{y0 + 16}" width="{cell - 24}" height="36" rx="4" fill="{t["panel"]}" stroke="{t["text"]}" stroke-opacity=".2"/>')
            cx = x + (cell - 24) / 2
            if icon:
                parts.append(inline(icon.format(key=key), cx - 19, y0 + 23, 22, t["text"]))
                parts.append(label(cx + 9, y0 + 39, "2", t["text"], HEADING))
            else:
                parts.append(f'<rect x="{cx - 34}" y="{y0 + 24}" width="68" height="20" rx="10" fill="#000" fill-opacity=".2" stroke="{t["text"]}" stroke-opacity=".15"/>')
                parts.append(label(cx - 8, y0 + 38, "SBX", t["text"], SMALL + ' fill-opacity=".5"'))
                parts.append(label(cx + 18, y0 + 38, "2", t["positive"], SMALL_BOLD))
            parts.append(label(cx, y0 + 74, text, t["dim"], CAPTION))
    return document(width, height * 2, parts)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for design in DESIGNS:
        (OUT / f"whale-{design}-sizes.svg").write_text(sizes_preview(design), encoding="utf-8")
    (OUT / "panel-icons.svg").write_text(panel_preview(), encoding="utf-8")
    print(f"Wrote previews to {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()

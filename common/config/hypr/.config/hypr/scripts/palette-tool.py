#!/usr/bin/env python3
"""Palette helpers for theme-apply.sh (THEME-2, DESIGN-4, D-184).

Commands:
  auto <image>
      Print the auto-detected Material scheme short name: "neutral" for
      low-colour images (< 40 colourfulness), else "tonal-spot" (the
      dots-hyprland scheme_for_image.py rule, computed with Pillow only).

  terminal <dark.json> <light.json> <active-mode> <foot-colors> <sequences>
           <scheme> <harmony> <threshold> <fg-boost> <force-dark>
      Derive term0…term15 for both palette files from an ANSI base scheme
      harmonised toward the palette primary (hue rotation limited by
      threshold, lightness boosted for contrast). The palette files are
      rewritten in place (same inode, so Quickshell's FileView watcher fires),
      then the foot colors file (both [colors-dark]/[colors-light] sections)
      and an OSC colour sequence file for the active theme are written.

Pure Python + Pillow (python-pillow is in common/dependencies/control-center.txt);
no extra palette package is needed.
"""

import colorsys
import json
import math
import os
import sys
from pathlib import Path

# Base ANSI palette before harmonisation (one dark, one light set).
BASE_TERMS = {
    "dark": {
        "term0": "#1E1E2E",
        "term1": "#F38BA8",
        "term2": "#A6E3A1",
        "term3": "#F9E2AF",
        "term4": "#89B4FA",
        "term5": "#CBA6F7",
        "term6": "#94E2D5",
        "term7": "#CDD6F4",
        "term8": "#585B70",
        "term9": "#F38BA8",
        "term10": "#A6E3A1",
        "term11": "#F9E2AF",
        "term12": "#89B4FA",
        "term13": "#CBA6F7",
        "term14": "#94E2D5",
        "term15": "#E6E9F0",
    },
    "light": {
        "term0": "#FAFAFA",
        "term1": "#E45649",
        "term2": "#50A14F",
        "term3": "#C18401",
        "term4": "#4078F2",
        "term5": "#A626A4",
        "term6": "#0184BC",
        "term7": "#383A42",
        "term8": "#A0A1A7",
        "term9": "#CA1243",
        "term10": "#73C991",
        "term11": "#D19A66",
        "term12": "#61AFEF",
        "term13": "#C678DD",
        "term14": "#56B6C2",
        "term15": "#202020",
    },
}


def parse_hex(value):
    h = str(value or "").strip().lstrip("#")
    if len(h) != 6:
        raise ValueError(f"invalid colour: {value!r}")
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def to_hex(rgb):
    return "#%02X%02X%02X" % tuple(
        max(0, min(255, int(round(c)))) for c in rgb
    )


def to_plain_hex(value):
    return to_hex(parse_hex(value)).lstrip("#")


def rgb_to_hls(value):
    r, g, b = (c / 255.0 for c in parse_hex(value))
    return colorsys.rgb_to_hls(r, g, b)


def hls_to_hex(h, l, s):
    r, g, b = colorsys.hls_to_rgb(h % 1.0, max(0.0, min(1.0, l)), s)
    return to_hex((r * 255.0, g * 255.0, b * 255.0))


def harmonize(color, primary, harmony, threshold):
    """Rotate the colour hue toward primary, capped at threshold degrees."""
    h, l, s = rgb_to_hls(color)
    ph, _, _ = rgb_to_hls(primary)
    delta = (ph - h + 0.5) % 1.0 - 0.5  # signed shortest hue distance
    diff = abs(delta)
    rotation = min(diff * harmony, threshold / 360.0)
    new_h = (h + (rotation if delta >= 0 else -rotation)) % 1.0
    return hls_to_hex(new_h, l, s)


def boost_tone(color, fg_boost, dark):
    """Raise (dark) or lower (light) lightness to separate ANSI from bg/fg."""
    h, l, s = rgb_to_hls(color)
    if dark:
        l = min(0.92, l + (1.0 - l) * fg_boost * 0.5)
    else:
        l = max(0.08, l * (1.0 - fg_boost))
    return hls_to_hex(h, l, s)


def get_role(roles, snake, camel=None):
    if snake in roles:
        return roles[snake]
    if camel and camel in roles:
        return roles[camel]
    return None


def generate_terms(roles, mode, scheme, harmony, threshold, fg_boost):
    dark = mode == "dark"
    base = BASE_TERMS[mode]
    out = {}

    background = get_role(roles, "background", "background") or base["term0"]
    on_surface = get_role(roles, "on_surface", "onSurface") or base["term15"]
    surface_low = (
        get_role(roles, "surface_container_low", "surfaceContainerLow")
        or get_role(roles, "surface", "surface")
        or background
    )

    # A monochrome scheme keeps the ANSI hues (only the background/foreground
    # follow the palette), as in dots-hyprland generate_colors_material.py.
    if scheme == "monochrome":
        for key, value in base.items():
            out[key] = value
        out["term0"] = background
        out["term15"] = boost_tone(on_surface, fg_boost, dark)
        return out

    primary = get_role(roles, "primary", "primary") or base["term4"]
    out["term0"] = to_hex(parse_hex(surface_low))
    out["term15"] = boost_tone(on_surface, fg_boost, dark)
    for i in range(1, 15):
        key = f"term{i}"
        color = harmonize(base[key], primary, harmony, threshold)
        out[key] = boost_tone(color, fg_boost, dark)
    return out


def write_json_in_place(path, data):
    """Rewrite a palette file without changing its inode (FileView watch)."""
    tmp = f"{path}.tmp"
    with open(tmp, "w", encoding="utf-8") as handle:
        json.dump(data, handle, indent=2)
        handle.write("\n")
    with open(tmp, "rb") as src, open(path, "wb") as dst:
        while True:
            chunk = src.read(65536)
            if not chunk:
                break
            dst.write(chunk)
    os.unlink(tmp)


def load_palette(path):
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    roles = data.get("roles")
    if not isinstance(roles, dict):
        raise ValueError(f"{path}: missing roles object")
    return data, roles


def write_foot_colors(path, dark_terms, light_terms, dark_roles, light_roles,
                      active_mode, force_dark):
    initial = "dark" if force_dark or active_mode == "dark" else "light"

    def section(title, terms, roles):
        selection_bg = (
            get_role(roles, "secondary_container", "secondaryContainer")
            or terms["term4"]
        )
        selection_fg = (
            get_role(roles, "on_secondary_container", "onSecondaryContainer")
            or terms["term0"]
        )
        lines = [
            f"[{title}]",
            f"foreground={to_plain_hex(terms['term7'])}",
            f"background={to_plain_hex(terms['term0'])}",
        ]
        for i in range(8):
            lines.append(f"regular{i}={to_plain_hex(terms[f'term{i}'])}")
        for i in range(8):
            lines.append(f"bright{i}={to_plain_hex(terms[f'term{8 + i}'])}")
        lines.extend(
            [
                f"selection-background={to_plain_hex(selection_bg)}",
                f"selection-foreground={to_plain_hex(selection_fg)}",
                f"cursor={to_plain_hex(terms['term7'])} "
                f"{to_plain_hex(terms['term0'])}",
            ]
        )
        return lines

    lines = [
        "# foot colors — generated by hypr/scripts/theme-apply.sh (D-184)",
        "# Do not edit: rewritten on every wallpaper, scheme, accent or theme.",
        f"initial-color-theme={initial}",
        "",
    ]
    lines.extend(section("colors-dark", dark_terms, dark_roles))
    lines.append("")
    lines.extend(section("colors-light", light_terms, light_roles))
    lines.append("")
    out = Path(path)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(lines), encoding="utf-8")


def write_sequences(path, terms, roles):
    selection_bg = (
        get_role(roles, "secondary_container", "secondaryContainer")
        or terms["term4"]
    )
    selection_fg = (
        get_role(roles, "on_secondary_container", "onSecondaryContainer")
        or terms["term0"]
    )
    parts = []
    for i in range(16):
        parts.append(f"\x1b]4;{i};{terms[f'term{i}']}\x1b\\")
    parts.extend(
        [
            f"\x1b]10;{terms['term7']}\x1b\\",  # foreground
            f"\x1b]11;{terms['term0']}\x1b\\",  # background
            f"\x1b]12;{terms['term7']}\x1b\\",  # cursor
            f"\x1b]17;{selection_bg}\x1b\\",  # highlight background
            f"\x1b]19;{selection_fg}\x1b\\",  # highlight foreground
        ]
    )
    out = Path(path)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("".join(parts), encoding="utf-8")


def cmd_auto(image_path):
    from PIL import Image

    image = Image.open(image_path).convert("RGB")
    image.thumbnail((128, 128))
    if hasattr(image, "get_flattened_data"):
        pixels = list(image.get_flattened_data())
    else:
        pixels = list(image.getdata())
    if not pixels:
        print("tonal-spot")
        return
    rg = [abs(r - g) for r, g, b in pixels]
    yb = [abs(0.5 * (r + g) - b) for r, g, b in pixels]
    mean_rg = sum(rg) / len(rg)
    mean_yb = sum(yb) / len(yb)
    std_rg = math.sqrt(sum((v - mean_rg) ** 2 for v in rg) / len(rg))
    std_yb = math.sqrt(sum((v - mean_yb) ** 2 for v in yb) / len(yb))
    colorfulness = math.sqrt(std_rg ** 2 + std_yb ** 2) + 0.3 * math.sqrt(
        mean_rg ** 2 + mean_yb ** 2
    )
    print("neutral" if colorfulness < 40 else "tonal-spot")


def cmd_terminal(argv):
    if len(argv) != 10:
        raise SystemExit(
            "usage: palette-tool.py terminal <dark.json> <light.json> "
            "<active-mode> <foot-colors> <sequences> <scheme> <harmony> "
            "<threshold> <fg-boost> <force-dark>"
        )
    dark_path, light_path, active_mode = argv[0], argv[1], argv[2]
    foot_path, seq_path, scheme = argv[3], argv[4], argv[5]
    harmony = float(argv[6])
    threshold = float(argv[7])
    fg_boost = float(argv[8])
    force_dark = argv[9] == "1"
    if active_mode not in ("dark", "light"):
        active_mode = "dark"

    dark_data, dark_roles = load_palette(dark_path)
    light_data, light_roles = load_palette(light_path)

    dark_terms = generate_terms(
        dark_roles, "dark", scheme, harmony, threshold, fg_boost
    )
    light_terms = generate_terms(
        light_roles, "light", scheme, harmony, threshold, fg_boost
    )

    for data, roles, terms in (
        (dark_data, dark_roles, dark_terms),
        (light_data, light_roles, light_terms),
    ):
        roles.update(terms)
        data["roles"] = roles

    write_foot_colors(
        foot_path, dark_terms, light_terms, dark_roles, light_roles,
        active_mode, force_dark
    )

    if force_dark or active_mode == "dark":
        write_sequences(seq_path, dark_terms, dark_roles)
    else:
        write_sequences(seq_path, light_terms, light_roles)

    write_json_in_place(dark_path, dark_data)
    write_json_in_place(light_path, light_data)


def main(argv):
    if len(argv) < 2:
        raise SystemExit("usage: palette-tool.py <auto|terminal> ...")
    command = argv[1]
    if command == "auto":
        if len(argv) != 3:
            raise SystemExit("usage: palette-tool.py auto <image>")
        cmd_auto(argv[2])
    elif command == "terminal":
        cmd_terminal(argv[2:])
    else:
        raise SystemExit(f"unknown command: {command}")


if __name__ == "__main__":
    main(sys.argv)

#!/usr/bin/env python3
"""Palette helpers for theme-apply.sh (THEME-2, DESIGN-4, D-184, D-187).

Commands:
  auto <image>
      Print the auto-detected Material scheme short name: "neutral" for
      low-colour images (< 40 colourfulness), else "tonal-spot" (the
      dots-hyprland scheme_for_image.py rule, computed with Pillow only).

  terminal <dark.json> <light.json> <active-mode> <foot-colors> <sequences>
           <scheme> <harmony> <threshold> <fg-boost> <force-dark> [apply]
      Derive term0…term15 for both palette files from an ANSI base scheme
      harmonised toward the palette primary (hue rotation limited by
      threshold, lightness boosted for contrast). The palette files are
      rewritten in place (same inode, so Quickshell's FileView watcher fires),
      then the foot colors file (both [colors-dark]/[colors-light] sections)
      and an OSC colour sequence file for the active theme are written. The
      extended prompt palette (232…255, starship prompt colours — D-242) is
      mapped to Material roles in both outputs.
      An optional 11th argument `apply` = 0 derives the terminal roles only
      (dots enableTerminal off — D-213): foot colours and OSC sequences are
      left untouched.

  apps <dark.json> <light.json> <active-mode> <kitty-theme> <qt-colors>
       <kde-colors>
      Write the per-app colour outputs for the active theme from the terminal
      roles produced by `terminal` (D-187, D-237): the kitty theme include, the
      qt6ct/qt5ct colour scheme (MaterialYou.conf — plain Qt apps) and a KDE
      colour scheme file (MaterialYou.colors — Dolphin).

  render <dark.json> <light.json> <active-mode> <template> <output>
         [<template> <output> ...]
      Render the stowed matugen templates (gtk-3.0/gtk-4.0 CSS, fuzzel,
      kdeglobals, hyprland colours) from the existing palette files, filling
      `{{ colors.<role>.<default|dark|light>.<hex|hex_stripped|red|green|blue> }}`
      from the role values in the JSON (D-225). Used by `theme-apply.sh
      --appearance` so a dark/light toggle switches the per-app outputs to the
      other cached palette without re-running matugen (which would rewrite the
      palette files and transiently reset `vibrancy` and the terminal roles).

Pure Python + Pillow (python-pillow is in common/dependencies/control-center.txt);
no extra palette package is needed.
"""

import colorsys
import json
import math
import os
import re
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


def prompt_palette_overrides(terms, roles):
    """ANSI 256-colour indices used by the starship prompt (D-242).

    The dots-hyprland starship.toml styles the prompt with the 256-colour
    grey ramp (235/240/243/244/245/252/255). Map those indices to Material
    palette roles here instead of the fixed xterm ramp, so the prompt follows
    the wallpaper palette in every terminal (the dots kitty-theme overrides
    are the same mapping; foot gets the same keys in [colors-dark]/light).
    """
    primary = role_color(roles, terms, "primary", "term4")
    secondary = role_color(roles, terms, "secondary", "term5")
    tertiary = role_color(roles, terms, "tertiary", "term6")
    error = role_color(roles, terms, "error", "term1")
    return {
        232: role_color(roles, terms, "on_primary", "term0"),
        233: role_color(roles, terms, "on_primary_container", "term0"),
        234: role_color(roles, terms, "on_secondary", "term0"),
        235: role_color(roles, terms, "on_secondary_container", "term0"),
        236: role_color(roles, terms, "on_tertiary", "term0"),
        237: role_color(roles, terms, "on_tertiary_container", "term0"),
        238: role_color(roles, terms, "on_error", "term0"),
        239: role_color(roles, terms, "on_error_container", "term0"),
        240: role_color(roles, terms, "on_primary", "term0"),
        243: primary,
        244: error,
        245: role_color(roles, terms, "outline_variant", "term8"),
        248: role_color(roles, terms, "error_container", "term1"),
        249: error,
        250: role_color(roles, terms, "tertiary_container", "term6"),
        251: tertiary,
        252: role_color(roles, terms, "secondary_container", "term5"),
        253: secondary,
        254: role_color(roles, terms, "primary_container", "term4"),
        255: primary,
    }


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
                # foot.ini(5): first value = text under the cursor, second
                # value = cursor colour itself. Inverted fg/bg (D-239).
                f"cursor={to_plain_hex(terms['term0'])} "
                f"{to_plain_hex(terms['term7'])}",
                "",
                "# Prompt/ANSI 256 overrides — starship prompt colours mapped",
                "# to Material palette roles (D-242; same mapping as kitty).",
            ]
        )
        for idx, colour in sorted(prompt_palette_overrides(terms, roles).items()):
            lines.append(f"{idx}={to_plain_hex(colour)}")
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
    # Prompt palette (D-242): live-update the starship prompt colour indices.
    for idx, colour in sorted(prompt_palette_overrides(terms, roles).items()):
        parts.append(f"\x1b]4;{idx};{colour}\x1b\\")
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


def rgb_str(value):
    """Convert a #RRGGBB colour to the decimal "r,g,b" form KDE schemes use."""
    r, g, b = parse_hex(value)
    return f"{r},{g},{b}"


def role_color(roles, terms, snake, fallback_term="term0"):
    value = get_role(roles, snake)
    if value:
        return value
    return terms.get(fallback_term, "#000000")


def write_kitty_theme(path, terms, roles):
    ov = prompt_palette_overrides(terms, roles)
    lines = [
        "# kitty theme — generated by hypr/scripts/theme-apply.sh "
        "(D-184, D-187).",
        "# Do not edit: rewritten on every wallpaper, scheme, accent or theme.",
        f"background            {terms['term0']}",
        f"foreground            {terms['term7']}",
        f"cursor                {terms['term7']}",
        f"cursor_text_color     {terms['term0']}",
        f"selection_background  {ov[252]}",
        f"selection_foreground  {ov[235]}",
        "",
    ]
    for i in range(16):
        lines.append(f"color{i:<17} {terms[f'term{i}']}")
    lines.extend(
        [
            "",
            "# Prompt/ANSI 256 overrides (dots-hyprland kitty theme, D-242).",
            f"color255              {ov[255]}",
            f"color254              {ov[254]}",
            f"color253              {ov[253]}",
            f"color252              {ov[252]}",
            f"color251              {ov[251]}",
            f"color250              {ov[250]}",
            f"color249              {ov[249]}",
            f"color248              {ov[248]}",
            "",
            f"color232              {ov[232]}",
            f"color233              {ov[233]}",
            f"color234              {ov[234]}",
            f"color235              {ov[235]}",
            f"color236              {ov[236]}",
            f"color237              {ov[237]}",
            f"color238              {ov[238]}",
            f"color239              {ov[239]}",
            f"color240              {ov[240]}",
            "",
            "# Colours that stay readable in both themes.",
            f"color243              {ov[243]}",
            f"color244              {ov[244]}",
            f"color245              {ov[245]}",
            "",
        ]
    )
    out = Path(path)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(lines), encoding="utf-8")


def argb_str(value):
    """Convert a #RRGGBB colour to the opaque #AARRGGBB form qt6ct uses."""
    r, g, b = parse_hex(value)
    return f"#ff{r:02x}{g:02x}{b:02x}"


def write_qt_colors(path, terms, roles):
    """Write a qt6ct/qt5ct colour scheme (QPalette role order, D-237)."""
    surface = role_color(roles, terms, "surface", "term0")
    on_surface = role_color(roles, terms, "on_surface", "term7")
    surface_low = role_color(roles, terms, "surface_container_low", "term0")
    surface_lowest = role_color(
        roles, terms, "surface_container_lowest", "term0"
    )
    surface_container = role_color(
        roles, terms, "surface_container", "term0"
    )
    surface_high = role_color(
        roles, terms, "surface_container_high", "term0"
    )
    primary = role_color(roles, terms, "primary", "term4")
    on_primary = role_color(roles, terms, "on_primary", "term0")
    tertiary = role_color(roles, terms, "tertiary", "term6")
    outline = role_color(roles, terms, "outline", "term8")
    outline_variant = role_color(
        roles, terms, "outline_variant", "term8"
    )

    # qt6ct order: WindowText, Button, Light, Midlight, Dark, Mid, Text,
    # BrightText, ButtonText, Base, Window, Shadow, Highlight, HighlightedText,
    # Link, LinkVisited, AlternateBase, ToolTipBase, ToolTipText,
    # PlaceholderText, Accent.
    active = [
        on_surface,        # WindowText
        surface_container, # Button
        surface_high,      # Light
        surface_high,      # Midlight
        surface_lowest,    # Dark
        surface_low,       # Mid
        on_surface,        # Text
        on_surface,        # BrightText
        on_surface,        # ButtonText
        surface_lowest,    # Base
        surface,           # Window
        outline_variant,   # Shadow
        primary,           # Highlight
        on_primary,        # HighlightedText
        primary,           # Link
        tertiary,          # LinkVisited
        surface_low,       # AlternateBase
        surface_high,      # ToolTipBase
        on_surface,        # ToolTipText
        outline,           # PlaceholderText
        primary,           # Accent
    ]
    disabled = list(active)
    for idx in (0, 6, 7, 8, 14, 15):
        disabled[idx] = outline
    disabled[12] = outline_variant
    disabled[13] = surface
    disabled[20] = outline
    inactive = list(active)
    inactive[12] = outline_variant

    def line(name, colours):
        return f"{name}=" + ", ".join(argb_str(c) for c in colours)

    lines = [
        "# qt6ct/qt5ct colour scheme — generated by hypr/scripts/theme-apply.sh "
        "(D-237).",
        "# Do not edit: rewritten on every wallpaper, scheme, accent or theme.",
        "[ColorScheme]",
        line("active_colors", active),
        line("disabled_colors", disabled),
        line("inactive_colors", inactive),
        "",
    ]
    out = Path(path)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(lines), encoding="utf-8")


def kde_colors_section(name, background, alternate, roles, terms,
                       foreground=None, selection=False):
    fg = foreground or role_color(roles, terms, "on_surface", "term7")
    inactive = role_color(roles, terms, "outline", "term8")
    active = role_color(roles, terms, "primary", "term4")
    link = role_color(roles, terms, "primary", "term4")
    visited = role_color(roles, terms, "tertiary", "term6")
    negative = role_color(roles, terms, "error", "term1")
    neutral = role_color(roles, terms, "tertiary", "term6")
    positive = role_color(roles, terms, "primary", "term4")
    focus = role_color(roles, terms, "primary", "term4")
    hover = role_color(roles, terms, "primary", "term4")

    lines = [
        f"[{name}]",
        f"BackgroundNormal={rgb_str(background)}",
        f"BackgroundAlternate={rgb_str(alternate)}",
    ]
    if selection:
        on_primary = role_color(roles, terms, "on_primary", "term0")
        lines.extend(
            [
                f"ForegroundNormal={rgb_str(on_primary)}",
                f"ForegroundInactive={rgb_str(on_primary)}",
                f"ForegroundActive={rgb_str(on_primary)}",
                f"ForegroundLink={rgb_str(on_primary)}",
                f"ForegroundVisited={rgb_str(on_primary)}",
                f"ForegroundNegative={rgb_str(role_color(roles, terms, 'on_error', 'term0'))}",
                f"ForegroundNeutral={rgb_str(on_primary)}",
                f"ForegroundPositive={rgb_str(on_primary)}",
            ]
        )
    else:
        lines.extend(
            [
                f"ForegroundNormal={rgb_str(fg)}",
                f"ForegroundInactive={rgb_str(inactive)}",
                f"ForegroundActive={rgb_str(active)}",
                f"ForegroundLink={rgb_str(link)}",
                f"ForegroundVisited={rgb_str(visited)}",
                f"ForegroundNegative={rgb_str(negative)}",
                f"ForegroundNeutral={rgb_str(neutral)}",
                f"ForegroundPositive={rgb_str(positive)}",
            ]
        )
    lines.extend(
        [
            f"DecorationFocus={rgb_str(focus)}",
            f"DecorationHover={rgb_str(hover)}",
            "",
        ]
    )
    return lines


def write_kde_scheme(path, terms, roles):
    surface = role_color(roles, terms, "surface", "term0")
    surface_high = role_color(
        roles, terms, "surface_container_high", "term0"
    )
    surface_container = role_color(
        roles, terms, "surface_container", "term0"
    )
    surface_low = role_color(roles, terms, "surface_container_low", "term0")
    surface_lowest = role_color(
        roles, terms, "surface_container_lowest", "term0"
    )
    primary = role_color(roles, terms, "primary", "term4")
    primary_container = role_color(
        roles, terms, "primary_container", "term4"
    )
    inverse_surface = role_color(roles, terms, "inverse_surface", "term0")
    inverse_on_surface = role_color(
        roles, terms, "inverse_on_surface", "term7"
    )
    outline = role_color(roles, terms, "outline", "term8")
    on_primary = role_color(roles, terms, "on_primary", "term0")
    on_surface = role_color(roles, terms, "on_surface", "term7")

    lines = [
        "# KDE colour scheme — generated by hypr/scripts/theme-apply.sh "
        "(D-187).",
        "# Replaces kde-material-you-colors output; do not edit.",
        "[ColorEffects:Disabled]",
        f"Color={rgb_str(outline)}",
        "ColorAmount=0",
        "ColorEffect=0",
        "ContrastAmount=0.65",
        "ContrastEffect=1",
        "IntensityAmount=0.1",
        "IntensityEffect=2",
        "",
        "[ColorEffects:Inactive]",
        "ChangeSelectionColor=true",
        f"Color={rgb_str(outline)}",
        "ColorAmount=0.025",
        "ColorEffect=2",
        "ContrastAmount=0.1",
        "ContrastEffect=2",
        "Enable=false",
        "IntensityAmount=0",
        "IntensityEffect=0",
        "",
    ]
    lines.extend(
        kde_colors_section(
            "Colors:Button", surface_container, surface_high, roles, terms
        )
    )
    lines.extend(
        kde_colors_section(
            "Colors:Complementary", surface_low, surface_container, roles,
            terms
        )
    )
    lines.extend(
        kde_colors_section(
            "Colors:Header", surface_container, surface_container, roles, terms
        )
    )
    lines.extend(
        kde_colors_section(
            "Colors:Header][Inactive", surface_container, surface_container,
            roles, terms
        )
    )
    lines.extend(
        kde_colors_section(
            "Colors:Selection", primary, primary_container, roles, terms,
            selection=True
        )
    )
    lines.extend(
        kde_colors_section(
            "Colors:Tooltip", inverse_surface, inverse_surface, roles, terms,
            foreground=inverse_on_surface
        )
    )
    lines.extend(
        kde_colors_section(
            "Colors:View", surface_lowest, surface_low, roles, terms
        )
    )
    lines.extend(
        kde_colors_section(
            "Colors:Window", surface, surface_high, roles, terms
        )
    )
    lines.extend(
        [
            "[General]",
            "ColorScheme=MaterialYou",
            "Name=Material You (generated)",
            "shadeSortColumn=true",
            "",
            "[KDE]",
            "contrast=4",
            "",
            "[WM]",
            f"activeBackground={rgb_str(surface_container)}",
            f"activeBlend={rgb_str(on_surface)}",
            f"activeForeground={rgb_str(on_surface)}",
            f"inactiveBackground={rgb_str(surface)}",
            f"inactiveBlend={rgb_str(outline)}",
            f"inactiveForeground={rgb_str(outline)}",
            "",
        ]
    )
    out = Path(path)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(lines), encoding="utf-8")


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
    if len(argv) not in (10, 11, 12):
        raise SystemExit(
            "usage: palette-tool.py terminal <dark.json> <light.json> "
            "<active-mode> <foot-colors> <sequences> <scheme> <harmony> "
            "<threshold> <fg-boost> <force-dark> [apply] [write-json]"
        )
    dark_path, light_path, active_mode = argv[0], argv[1], argv[2]
    foot_path, seq_path, scheme = argv[3], argv[4], argv[5]
    harmony = float(argv[6])
    threshold = float(argv[7])
    fg_boost = float(argv[8])
    force_dark = argv[9] == "1"
    apply_terminal = len(argv) < 11 or argv[10] != "0"
    # write-json = 0 keeps the palette files untouched (D-225): when only the
    # active mode changed, the roles (incl. term0…term15 and vibrancy) are
    # already current and rewriting them would fire the shell's FileView
    # watchers for nothing.
    write_json = len(argv) < 12 or argv[11] != "0"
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

    if apply_terminal:
        write_foot_colors(
            foot_path, dark_terms, light_terms, dark_roles, light_roles,
            active_mode, force_dark
        )

        if force_dark or active_mode == "dark":
            write_sequences(seq_path, dark_terms, dark_roles)
        else:
            write_sequences(seq_path, light_terms, light_roles)

    if write_json:
        write_json_in_place(dark_path, dark_data)
        write_json_in_place(light_path, light_data)


def cmd_apps(argv):
    if len(argv) != 6:
        raise SystemExit(
            "usage: palette-tool.py apps <dark.json> <light.json> "
            "<active-mode> <kitty-theme> <qt-colors> <kde-colors>"
        )
    dark_path, light_path, active_mode = argv[0], argv[1], argv[2]
    kitty_path, qt_path, kde_path = argv[3], argv[4], argv[5]
    if active_mode not in ("dark", "light"):
        active_mode = "dark"

    if active_mode == "light":
        _, roles = load_palette(light_path)
    else:
        _, roles = load_palette(dark_path)
    missing = [f"term{i}" for i in range(16) if f"term{i}" not in roles]
    if missing:
        raise SystemExit(
            "palette-tool: missing terminal roles (" + ", ".join(missing)
            + ") — run `terminal` first"
        )
    terms = {f"term{i}": roles[f"term{i}"] for i in range(16)}

    write_kitty_theme(kitty_path, terms, roles)
    write_qt_colors(qt_path, terms, roles)
    write_kde_scheme(kde_path, terms, roles)


TEMPLATE_VAR = re.compile(
    r"\{\{\s*colors\.([a-z0-9_]+)\.(default|dark|light)\."
    r"(hex|hex_stripped|red|green|blue)\s*\}\}"
)


def render_template(text, roles_by_mode):
    """Substitute matugen colour variables with values from the palette JSON."""

    def replace(match):
        role, mode, prop = match.group(1), match.group(2), match.group(3)
        value = roles_by_mode[mode].get(role)
        if not isinstance(value, str):
            return match.group(0)
        try:
            r, g, b = parse_hex(value)
        except ValueError:
            return match.group(0)
        if prop == "hex":
            return "#%02x%02x%02x" % (r, g, b)
        if prop == "hex_stripped":
            return "%02x%02x%02x" % (r, g, b)
        return {"red": str(r), "green": str(g), "blue": str(b)}[prop]

    return TEMPLATE_VAR.sub(replace, text)


def cmd_render(argv):
    # <dark> <light> <mode> followed by one or more <template> <output> pairs
    if len(argv) < 5 or len(argv) % 2 == 0:
        raise SystemExit(
            "usage: palette-tool.py render <dark.json> <light.json> "
            "<active-mode> <template> <output> [<template> <output> ...]"
        )
    dark_path, light_path, active_mode = argv[0], argv[1], argv[2]
    if active_mode not in ("dark", "light"):
        active_mode = "dark"
    _, dark_roles = load_palette(dark_path)
    _, light_roles = load_palette(light_path)
    roles_by_mode = {
        "dark": dark_roles,
        "light": light_roles,
        "default": dark_roles if active_mode == "dark" else light_roles,
    }
    rest = argv[3:]
    for i in range(0, len(rest), 2):
        template_path, output_path = rest[i], rest[i + 1]
        try:
            text = Path(template_path).read_text(encoding="utf-8")
        except OSError as exc:
            print(
                f"palette-tool: cannot read {template_path}: {exc}",
                file=sys.stderr,
            )
            continue
        rendered = render_template(text, roles_by_mode)
        out = Path(output_path)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(rendered, encoding="utf-8")


def main(argv):
    if len(argv) < 2:
        raise SystemExit(
            "usage: palette-tool.py <auto|terminal|apps|render> ..."
        )
    command = argv[1]
    if command == "auto":
        if len(argv) != 3:
            raise SystemExit("usage: palette-tool.py auto <image>")
        cmd_auto(argv[2])
    elif command == "terminal":
        cmd_terminal(argv[2:])
    elif command == "apps":
        cmd_apps(argv[2:])
    elif command == "render":
        cmd_render(argv[2:])
    else:
        raise SystemExit(f"unknown command: {command}")


if __name__ == "__main__":
    main(sys.argv)

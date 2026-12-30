#!/usr/bin/env python3
"""Pick the least/most busy region of the wallpaper for background widgets.

D-201: port of dots least_busy_region.py without its OpenCV dependency — the
repo already installs python-pillow (control-center.txt / shell.txt). The
image is resized to cover the screen, downscaled for analysis, and a sliding
window variance search (integral images) finds the calmest or busiest area of
the same pixel size as the widget. Prints one JSON object:
  {"center_x": <screen px>, "center_y": <screen px>, "dominant_color": "#rrggbb"}
"""

import argparse
import json
import sys

try:
    from PIL import Image
except Exception as exc:  # pragma: no cover - missing dependency
    sys.stderr.write("least-busy-region: python-pillow missing: %s\n" % exc)
    sys.exit(1)


def center_crop(img, target_w, target_h):
    w, h = img.size
    if w == target_w and h == target_h:
        return img
    x1 = max(0, (w - target_w) // 2)
    y1 = max(0, (h - target_h) // 2)
    return img.crop((x1, y1, x1 + target_w, y1 + target_h))


def rgb_to_hex(rgb):
    r, g, b = [int(max(0, min(255, round(v)))) for v in rgb[:3]]
    return "#%02X%02X%02X" % (r, g, b)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--screen-width", type=int, default=0)
    parser.add_argument("--screen-height", type=int, default=0)
    parser.add_argument("--width", type=int, default=300)
    parser.add_argument("--height", type=int, default=300)
    parser.add_argument("--horizontal-padding", type=int, default=200)
    parser.add_argument("--vertical-padding", type=int, default=200)
    parser.add_argument("--busiest", action="store_true")
    parser.add_argument("image")
    args = parser.parse_args()

    try:
        img = Image.open(args.image)
    except Exception as exc:
        sys.stderr.write("least-busy-region: cannot open %s: %s\n" % (args.image, exc))
        sys.exit(1)

    img = img.convert("RGB")
    sw = args.screen_width if args.screen_width > 0 else img.width
    sh = args.screen_height if args.screen_height > 0 else img.height

    # Scale to cover the screen, then center-crop to the screen size.
    scale = max(sw / img.width, sh / img.height)
    new_w = max(1, int(round(img.width * scale)))
    new_h = max(1, int(round(img.height * scale)))
    img = img.resize((new_w, new_h), Image.LANCZOS)
    img = center_crop(img, sw, sh)

    # Downscale for a fast pure-Python integral-image search.
    aw = 240
    ah = max(1, int(round(aw * sh / sw)))
    rgb_small = img.resize((aw, ah), Image.BOX)
    gray = rgb_small.convert("L")
    px = list(gray.getdata())

    def region_size_px(size, screen, axis):
        return max(1, int(round(size * axis / float(screen))))

    rw = min(aw, region_size_px(args.width, sw, aw))
    rh = min(ah, region_size_px(args.height, sh, ah))
    pad_x = min(max(0, args.horizontal_padding * aw // max(1, sw)), (aw - rw) // 2)
    pad_y = min(max(0, args.vertical_padding * ah // max(1, sh)), (ah - rh) // 2)

    # Integral images of intensity and intensity squared.
    integral = [[0.0] * (aw + 1) for _ in range(ah + 1)]
    integral_sq = [[0.0] * (aw + 1) for _ in range(ah + 1)]
    for y in range(ah):
        row_sum = 0.0
        row_sq = 0.0
        base = y * aw
        up = integral[y]
        up_sq = integral_sq[y]
        cur = integral[y + 1]
        cur_sq = integral_sq[y + 1]
        for x in range(aw):
            v = float(px[base + x])
            row_sum += v
            row_sq += v * v
            cur[x + 1] = up[x + 1] + row_sum
            cur_sq[x + 1] = up_sq[x + 1] + row_sq

    def box_sum(table, x1, y1, x2, y2):
        return table[y2][x2] - table[y1][x2] - table[y2][x1] + table[y1][x1]

    area = float(rw * rh)
    stride = 2
    best_val = None
    best_pos = (pad_x + rw // 2, pad_y + rh // 2)
    x_end = max(pad_x, aw - rw - pad_x)
    y_end = max(pad_y, ah - rh - pad_y)
    for y in range(pad_y, y_end + 1, stride):
        for x in range(pad_x, x_end + 1, stride):
            s = box_sum(integral, x, y, x + rw, y + rh)
            s2 = box_sum(integral_sq, x, y, x + rw, y + rh)
            mean = s / area
            var = s2 / area - mean * mean
            if best_val is None or (var > best_val if args.busiest else var < best_val):
                best_val = var
                best_pos = (x + rw // 2, y + rh // 2)

    cx = best_pos[0] * sw / float(aw)
    cy = best_pos[1] * sh / float(ah)

    # Dominant (average) colour of the picked region in the full-size image.
    x1 = max(0, int(round((best_pos[0] - rw / 2.0) * sw / float(aw))))
    y1 = max(0, int(round((best_pos[1] - rh / 2.0) * sh / float(ah))))
    x2 = min(sw, x1 + max(1, args.width))
    y2 = min(sh, y1 + max(1, args.height))
    crop = img.crop((x1, y1, max(x1 + 1, x2), max(y1 + 1, y2)))
    crop_small = crop.resize((1, 1), Image.BOX)
    dominant = rgb_to_hex(crop_small.getpixel((0, 0)))

    print(json.dumps({
        "center_x": round(cx, 1),
        "center_y": round(cy, 1),
        "dominant_color": dominant
    }))


if __name__ == "__main__":
    main()

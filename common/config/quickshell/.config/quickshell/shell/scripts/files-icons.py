#!/usr/bin/env python3
"""files-icons.py — icon-theme repairs for the "System icons" style (D-301).

Qt's SVG renderer draws icons that use masks or filters with a black box behind
them (Adwaita package-x-generic, x-office-spreadsheet, user-trash, …). This
one-shot helper finds those icons in the theme named by QS_ICON_THEME and the
themes it inherits, renders them with librsvg (rsvg-convert) into
~/.cache/files/icons/<theme>/ and prints {"<icon name>": "<png path>"}.
Rendered files are reused while they are newer than their source.
"""
import configparser
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

CONTEXTS = ("mimetypes", "mimes", "places", "devices")
SIZE = "256"


def theme_dirs(name):
    data = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    home = os.path.expanduser("~")
    bases = [os.path.join(home, ".icons"), os.path.join(home, ".local/share/icons")]
    bases += [os.path.join(d, "icons") for d in data.split(":") if d]
    return [d for d in (os.path.join(b, name) for b in bases) if os.path.isdir(d)]


def theme_chain(name):
    """The theme followed by everything it inherits, nearest first."""
    chain, queue = [], [name]
    while queue:
        current = queue.pop(0)
        if current in chain or not theme_dirs(current):
            continue
        chain.append(current)
        for directory in theme_dirs(current):
            parser = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                parser.read(os.path.join(directory, "index.theme"), encoding="utf-8")
                inherits = parser.get("Icon Theme", "Inherits", fallback="")
            except (configparser.Error, UnicodeDecodeError):
                continue
            queue += [t.strip() for t in inherits.split(",") if t.strip()]
    return chain


def rank(path):
    """Prefer scalable sources, then the largest size directory."""
    if "/scalable/" in path:
        return 10000
    sizes = [int(n) for n in re.findall(r"/(\d+)(?:x\d+)?(?=/)", path)]
    return max(sizes, default=0)


def theme_icons(theme):
    """{name: best file} of one theme; a name with no SVG maps to ""."""
    best = {}
    for base in theme_dirs(theme):
        for root, _dirs, files in os.walk(base, followlinks=True):
            if not any(part in CONTEXTS for part in root[len(base):].split("/")):
                continue
            for filename in files:
                name, ext = os.path.splitext(filename)
                if ext not in (".svg", ".png") or name.endswith("-symbolic"):
                    continue
                path = os.path.join(root, filename) if ext == ".svg" else ""
                if name not in best or rank(path) > rank(best[name]):
                    best[name] = path
    return best


def needs_repair(path):
    try:
        with open(path, "rb") as handle:
            data = handle.read()
    except OSError:
        return False
    return b"<mask" in data or b"<filter" in data


def render(job):
    name, source, target = job
    try:
        if not (os.path.exists(target)
                and os.path.getmtime(target) >= os.path.getmtime(source)):
            partial = target + ".part"
            subprocess.run(["rsvg-convert", "-a", "-w", SIZE, "-h", SIZE,
                            "-o", partial, source],
                           check=True, capture_output=True, timeout=10)
            os.replace(partial, target)
    except (OSError, subprocess.SubprocessError):
        return None
    return name, target


def main():
    theme = os.environ.get("QS_ICON_THEME", "")
    if not theme or "/" in theme or theme.startswith("."):
        print("{}")
        return 0
    cache = os.path.join(os.path.expanduser("~/.cache/files/icons"), theme)
    os.makedirs(cache, exist_ok=True)
    seen, jobs = set(), []
    for current in theme_chain(theme):
        for name, path in theme_icons(current).items():
            if name in seen:
                continue
            seen.add(name)
            if path and needs_repair(path):
                jobs.append((name, path, os.path.join(cache, name + ".png")))
    with ThreadPoolExecutor(max_workers=4) as pool:
        print(json.dumps(dict(r for r in pool.map(render, jobs) if r)))
    return 0


if __name__ == "__main__":
    sys.exit(main())

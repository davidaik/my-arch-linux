#!/usr/bin/env python3
"""files-openwith.py — list applications able to open a MIME type.

Phase 12 (FILES-29; D-268). Scans the freedesktop desktop entries for
MimeType= entries matching the MIME type and adds the recommendations from
`gio mime <mime>`, printing a JSON list of desktop ids (the .desktop basename
without the suffix) that the Files Open With chooser intersects with
Quickshell's DesktopEntries list.

  files-openwith.py application/pdf
  files-openwith.py --set application/pdf org.gnome.Evince.desktop
"""

import glob
import json
import os
import subprocess
import sys


def mime_matches(entry_mime, wanted):
    if entry_mime == wanted:
        return True
    if entry_mime.endswith("/*") and wanted.startswith(entry_mime[:-1]):
        return True
    return False


def desktop_dirs():
    home = os.path.expanduser("~")
    xdg = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    dirs = [os.path.join(home, ".local/share/applications"),
            os.path.join(home, ".local/share/flatpak/exports/share/applications"),
            "/var/lib/flatpak/exports/share/applications"]
    for base in xdg.split(":"):
        if base:
            dirs.append(os.path.join(base, "applications"))
    return dirs


def scan_mime(mime):
    ids = []
    seen = set()
    for directory in desktop_dirs():
        for path in sorted(glob.glob(os.path.join(directory, "*.desktop"))):
            try:
                with open(path, "r", encoding="utf-8", errors="replace") as fh:
                    text = fh.read()
            except OSError:
                continue
            if "\nNoDisplay=true" in text or "\nHidden=true" in text:
                continue
            for line in text.splitlines():
                if line.startswith("MimeType="):
                    types = [t.strip() for t in line[len("MimeType="):].split(";") if t.strip()]
                    if any(mime_matches(t, mime) for t in types):
                        desktop_id = os.path.basename(path)
                        if desktop_id not in seen:
                            seen.add(desktop_id)
                            ids.append(desktop_id)
                    break
    # gio mime recommendations (default + recommended applications)
    try:
        out = subprocess.run(["gio", "mime", mime], capture_output=True, text=True, timeout=5)
        section = ""
        for line in out.stdout.splitlines():
            line = line.strip()
            if line.endswith(":"):
                section = line
                continue
            if "recommended" in section or "registered" in section or "default" in section:
                if line and not line.startswith("No ") and len(line) < 120:
                    token = line.split()[0]
                    if token.endswith(".desktop") and token not in seen:
                        seen.add(token)
                        ids.append(token)
    except (OSError, subprocess.SubprocessError):
        pass
    return ids


def set_default(mime, desktop_id):
    desktop = desktop_id if desktop_id.endswith(".desktop") else desktop_id + ".desktop"
    try:
        proc = subprocess.run(["xdg-mime", "default", desktop, mime],
                              capture_output=True, text=True, timeout=10)
        return proc.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def main(argv):
    if len(argv) >= 2 and argv[1] == "--set" and len(argv) >= 4:
        ok = set_default(argv[2], argv[3])
        sys.stdout.write(json.dumps({"ok": ok, "mime": argv[2], "desktop": argv[3]}) + "\n")
        return 0 if ok else 1
    mime = argv[1] if len(argv) > 1 else "application/octet-stream"
    ids = scan_mime(mime)
    sys.stdout.write(json.dumps({"mime": mime, "ids": ids,
                                 "names": [i[:-8] if i.endswith(".desktop") else i for i in ids]}) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

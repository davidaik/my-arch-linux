#!/usr/bin/env python3
"""files-trash.py — Trash backend for the Files surface.

Phase 12 (FILES-13; D-256). Uses `gio trash` for restore/empty so the freedesktop
Trash spec is respected, with a direct .trashinfo/files fallback when gio is
unavailable.

  files-trash.py restore <original-path>...
  files-trash.py empty
  files-trash.py info <trashed-path>...

Prints JSON lines: {"event":"error",...} / {"event":"done",...}.
"""

import json
import os
import shutil
import subprocess
import sys
import urllib.parse


def emit(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def trash_dirs():
    home = os.path.expanduser("~")
    return os.path.join(home, ".local", "share", "Trash")


def restore_one(path):
    """Restore a trashed item back to its original location."""
    paths = [path]
    # 1. gio trash --restore expects the trashed path.
    try:
        proc = subprocess.run(["gio", "trash", "--restore"] + paths,
                              capture_output=True, text=True, timeout=60)
        if proc.returncode == 0:
            return None
    except OSError:
        pass
    # 2. Direct fallback from the .trashinfo sidecar.
    data = trash_dirs()
    files_dir = os.path.join(data, "files")
    info_dir = os.path.join(data, "info")
    basename = os.path.basename(path.rstrip("/"))
    trashed = path if os.path.exists(path) else os.path.join(files_dir, basename)
    info_path = os.path.join(info_dir, basename + ".trashinfo")
    original = ""
    deleted = ""
    try:
        with open(info_path, "r", encoding="utf-8", errors="replace") as fh:
            for line in fh:
                line = line.strip()
                if line.startswith("Path="):
                    original = urllib.parse.unquote(line[5:])
                elif line.startswith("DeletionDate="):
                    deleted = line[13:]
    except OSError:
        return "No trash metadata for %s" % basename
    if not original:
        return "No original path recorded for %s" % basename
    if not os.path.lexists(trashed):
        return "Trashed file is missing: %s" % trashed
    os.makedirs(os.path.dirname(original), exist_ok=True)
    destination = original
    if os.path.lexists(destination):
        stem, dot, ext = os.path.basename(original).partition(".")
        index = 1
        while True:
            candidate = os.path.join(os.path.dirname(original),
                                     "%s (%d)%s" % (stem, index, ("." + ext) if dot else ""))
            if not os.path.lexists(candidate):
                destination = candidate
                break
            index += 1
    try:
        shutil.move(trashed, destination)
    except OSError as exc:
        return str(exc)
    try:
        os.unlink(info_path)
    except OSError:
        pass
    return None


def empty_trash():
    try:
        proc = subprocess.run(["gio", "trash", "--empty"], capture_output=True, text=True, timeout=120)
        if proc.returncode == 0:
            return None
    except OSError:
        pass
    data = trash_dirs()
    files_dir = os.path.join(data, "files")
    info_dir = os.path.join(data, "info")
    for name in os.listdir(files_dir) if os.path.isdir(files_dir) else []:
        target = os.path.join(files_dir, name)
        try:
            if os.path.isdir(target) and not os.path.islink(target):
                shutil.rmtree(target)
            else:
                os.unlink(target)
        except OSError as exc:
            return str(exc)
    for name in os.listdir(info_dir) if os.path.isdir(info_dir) else []:
        try:
            os.unlink(os.path.join(info_dir, name))
        except OSError:
            pass
    return None


def main(argv):
    if len(argv) < 2:
        emit({"event": "error", "message": "missing action"})
        return 2
    action = argv[1]
    paths = argv[2:]
    if action == "restore":
        errors = []
        for path in paths:
            err = restore_one(path)
            if err:
                errors.append({"path": path, "message": err})
                emit({"event": "error", "path": path, "message": err})
        emit({"event": "done", "done": len(paths) - len(errors), "total": len(paths), "errors": errors})
        return 0 if not errors else 1
    if action == "empty":
        err = empty_trash()
        if err:
            emit({"event": "error", "path": "trash", "message": err})
            emit({"event": "done", "done": 0, "total": 1, "errors": [{"path": "trash", "message": err}]})
            return 1
        emit({"event": "done", "done": 1, "total": 1, "errors": []})
        return 0
    if action == "info":
        out = []
        for path in paths:
            base = os.path.basename(path.rstrip("/"))
            info_path = os.path.join(trash_dirs(), "info", base + ".trashinfo")
            original = ""
            deleted = ""
            try:
                with open(info_path, "r", encoding="utf-8", errors="replace") as fh:
                    for line in fh:
                        line = line.strip()
                        if line.startswith("Path="):
                            original = urllib.parse.unquote(line[5:])
                        elif line.startswith("DeletionDate="):
                            deleted = line[13:]
            except OSError:
                pass
            out.append({"path": path, "original": original, "deleted": deleted})
        sys.stdout.write(json.dumps({"items": out}) + "\n")
        return 0
    emit({"event": "error", "message": "unknown action: %s" % action})
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))

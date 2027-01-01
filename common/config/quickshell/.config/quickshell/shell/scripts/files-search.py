#!/usr/bin/env python3
"""files-search.py — recursive deep search helper for the Files surface.

Phase 12 (FILES-50, FILES-51; D-278). Streams one JSON object per line:

    {"path": "/abs/file", "name": "file", "kind": "file", "size": 123}

Uses `fd` when installed, falling back to `rg --files --hidden --no-ignore` and
finally to an os.walk scan, so deep search works with the base tools. The UI
cancels the Process to stop the search (no daemon, no index).
"""

import json
import os
import shutil
import subprocess
import sys

TYPE_EXT = {
    "image": {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg", ".tif", ".tiff", ".heic"},
    "video": {".mp4", ".mkv", ".webm", ".mov", ".avi", ".m4v", ".flv"},
    "audio": {".mp3", ".flac", ".ogg", ".opus", ".wav", ".m4a", ".aac"},
    "document": {".pdf", ".txt", ".md", ".odt", ".doc", ".docx", ".xls", ".xlsx", ".ppt", ".pptx", ".epub"},
    "archive": {".zip", ".tar", ".gz", ".xz", ".zst", ".7z", ".bz2", ".rar"},
    "code": {".qml", ".py", ".sh", ".js", ".ts", ".c", ".h", ".cpp", ".rs", ".go", ".lua", ".json", ".yaml", ".yml", ".toml"},
}


def emit(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def kind_for(path):
    try:
        st = os.lstat(path)
    except OSError:
        return None
    if os.path.isdir(path):
        return "dir", 0
    size = st.st_size if os.path.isfile(path) else 0
    return "file", size


def matches(path, name, kind, query, files_only, dirs_only, type_filter):
    if files_only and kind != "file":
        return False
    if dirs_only and kind != "dir":
        return False
    if query and query.lower() not in name.lower() and query.lower() not in path.lower():
        return False
    if type_filter:
        exts = TYPE_EXT.get(type_filter)
        if exts is not None:
            if kind == "dir":
                return False
            if os.path.splitext(name)[1].lower() not in exts:
                return False
    return True


def main(argv):
    root = os.path.expanduser("~")
    query = ""
    files_only = False
    dirs_only = False
    type_filter = ""
    everywhere = False
    i = 1
    while i < len(argv):
        arg = argv[i]
        if arg == "--root" and i + 1 < len(argv):
            root = os.path.abspath(os.path.expanduser(argv[i + 1]))
            i += 2
        elif arg == "--query" and i + 1 < len(argv):
            query = argv[i + 1]
            i += 2
        elif arg == "--type" and i + 1 < len(argv):
            type_filter = argv[i + 1]
            i += 2
        elif arg == "--files-only":
            files_only = True
            i += 1
        elif arg == "--dirs-only":
            dirs_only = True
            i += 1
        elif arg == "--everywhere":
            everywhere = True
            i += 1
        else:
            i += 1
    if everywhere:
        root = os.path.expanduser("~")

    candidates = []
    if shutil.which("fd"):
        cmd = ["fd", "--hidden", "--no-ignore", "--color=never", "--print0"]
        if files_only:
            cmd += ["--type", "f"]
        elif dirs_only:
            cmd += ["--type", "d"]
        if query:
            cmd += ["--fixed-strings"]
        cmd += ["." if not query else query, root]
        try:
            proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
            buf = b""
            while True:
                chunk = proc.stdout.read(4096)
                if not chunk:
                    break
                buf += chunk
                parts = buf.split(b"\0")
                buf = parts.pop()
                for part in parts:
                    path = part.decode("utf-8", "replace")
                    if path:
                        candidates.append(path)
        except OSError:
            candidates = []
    elif shutil.which("rg"):
        cmd = ["rg", "--files", "--hidden", "--no-messages"]
        if query:
            cmd += ["--glob", "*" + query + "*"]
        try:
            proc = subprocess.Popen(cmd, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
            for line in proc.stdout:
                path = os.path.join(root, line.decode("utf-8", "replace").rstrip("\n"))
                candidates.append(path)
        except OSError:
            candidates = []
    else:
        for dirpath, dirnames, filenames in os.walk(root, followlinks=False):
            for name in filenames:
                candidates.append(os.path.join(dirpath, name))
            for name in dirnames:
                candidates.append(os.path.join(dirpath, name))

    count = 0
    for path in candidates:
        if count >= 5000:
            break
        info = kind_for(path)
        if info is None:
            continue
        kind, size = info
        name = os.path.basename(path.rstrip("/"))
        if not matches(path, name, kind, query, files_only, dirs_only, type_filter):
            continue
        emit({"path": path, "name": name, "kind": kind, "size": size})
        count += 1
    emit({"event": "done", "count": count})
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except BrokenPipeError:
        sys.exit(0)
    except KeyboardInterrupt:
        sys.exit(130)

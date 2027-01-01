#!/usr/bin/env python3
"""files-ops.py — file operations engine for the Files surface.

Phase 12 (FILES-27…FILES-48; D-267, D-269, D-270, D-271, D-275). Streams one
JSON event per line on stdout so the Files window can show an inline progress
card with a Stop button; stdout is closed when the UI stops the Process.

Events:
  {"event":"progress","current":<name>,"done":<n>,"total":<n>,"bytesDone":<b>,"bytesTotal":<b>}
  {"event":"conflict","path":<path>,"policy":<policy>}
  {"event":"error","path":<path>,"message":<text>}
  {"event":"done","done":<n>,"total":<n>,"errors":[...]}

Operations:
  op=capture-trash  (argument: path...)      — read .trashinfo original path
  op=preflight      --dest DIR --src path... — print JSON conflicts and exit
  op=copy|move      --dest DIR [--policy replace|skip|rename] [--sources ...]
  op=trash          --src path...
  op=delete         --src path...
  op=mkdir          --dest DIR --name NAME
  op=newdoc         --template PATH --dest DIR --name NAME
  op=rename         --src PATH --name NAME [--policy replace]
  op=link           --src PATH [--dest DIR] [--name NAME]
  op=compress       --archive PATH --format zip|tar.gz|tar.xz|tar.zst|7z --src path...
  op=extract        --archive PATH --dest DIR [--subfolder]
  op=chmod          --src PATH --mode 755
  op=duplicate?     — not in the menu (D-267)
"""

import json
import os
import shutil
import stat
import subprocess
import sys
import time


def emit(event):
    sys.stdout.write(json.dumps(event, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def unique_target(dest_dir, name):
    base = os.path.join(dest_dir, name)
    if not os.path.lexists(base):
        return base
    stem, dot, ext = name.partition(".")
    if dot and not name.startswith("."):
        index = 1
        while True:
            candidate = os.path.join(dest_dir, "%s (%d).%s" % (stem, index, ext))
            if not os.path.lexists(candidate):
                return candidate
            index += 1
    index = 1
    while True:
        candidate = os.path.join(dest_dir, "%s (%d)" % (name, index))
        if not os.path.lexists(candidate):
            return candidate
        index += 1


def resolve_target(dest_dir, src, policy):
    """Return (target_path, action) with action replace|skip|rename|new."""
    name = os.path.basename(src.rstrip("/"))
    target = os.path.join(dest_dir, name)
    if not os.path.lexists(target):
        return target, "new"
    if policy == "skip":
        return target, "skip"
    if policy == "rename":
        return unique_target(dest_dir, name), "rename"
    return target, "replace"


def remove_target(path):
    if os.path.islink(path) or os.path.isfile(path):
        os.unlink(path)
    elif os.path.isdir(path):
        shutil.rmtree(path)


def path_size(path, seen=None):
    if seen is None:
        seen = set()
    total = 0
    try:
        st = os.lstat(path)
    except OSError:
        return 0
    if stat.S_ISLNK(st.st_mode):
        return 0
    if stat.S_ISREG(st.st_mode):
        return st.st_size
    if stat.S_ISDIR(st.st_mode):
        try:
            real = os.path.realpath(path)
            if real in seen:
                return 0
            seen.add(real)
            for root, dirs, files in os.walk(path, followlinks=False):
                for name in files:
                    fp = os.path.join(root, name)
                    try:
                        fst = os.lstat(fp)
                        if stat.S_ISREG(fst.st_mode):
                            total += fst.st_size
                    except OSError:
                        pass
                for name in dirs:
                    dp = os.path.join(root, name)
                    if os.path.islink(dp):
                        continue
        except OSError:
            pass
    return total


def copy_one(src, dst, state):
    """Copy a file or directory without following symlinks, reporting bytes."""
    st = os.lstat(src)
    if stat.S_ISLNK(st.st_mode):
        link = os.readlink(src)
        os.symlink(link, dst)
        return
    if stat.S_ISDIR(st.st_mode):
        os.makedirs(dst, exist_ok=True)
        shutil.copystat(src, dst, follow_symlinks=False)
        for name in os.listdir(src):
            copy_one(os.path.join(src, name), os.path.join(dst, name), state)
        return
    if stat.S_ISREG(st.st_mode):
        os.makedirs(os.path.dirname(dst) or ".", exist_ok=True)
        try:
            with open(src, "rb") as fin, open(dst, "wb") as fout:
                while True:
                    chunk = fin.read(1024 * 1024)
                    if not chunk:
                        break
                    fout.write(chunk)
                    state["bytesDone"] += len(chunk)
                    state["lastEmit"] = emit_progress(state)
            shutil.copystat(src, dst, follow_symlinks=False)
        except Exception:
            try:
                if os.path.exists(dst):
                    os.unlink(dst)
            except OSError:
                pass
            raise
        return
    # FIFOs, sockets, device nodes: skip quietly (no silent data loss for files)
    emit({"event": "error", "path": src, "message": "Skipped special file"})


def emit_progress(state):
    emit({
        "event": "progress",
        "current": state.get("current", ""),
        "done": state.get("done", 0),
        "total": state.get("total", 0),
        "bytesDone": state.get("bytesDone", 0),
        "bytesTotal": state.get("bytesTotal", 0),
    })
    return time.time()


def operation_args(argv):
    args = {"src": [], "sources": [], "_flags": []}
    i = 2
    while i < len(argv):
        arg = argv[i]
        if arg.startswith("--"):
            key = arg[2:]
            if key in ("subfolder", "confirm"):
                args["_flags"].append(key)
                i += 1
                continue
            if i + 1 >= len(argv):
                break
            value = argv[i + 1]
            if key in ("src", "sources"):
                if key == "src":
                    args["src"].append(value)
                else:
                    args["sources"].append(value)
            else:
                args[key] = value
            i += 2
        else:
            if args.get("op") == "capture-trash":
                args["src"].append(arg)
            else:
                args["sources"].append(arg)
            i += 1
    return args


def main(argv):
    if len(argv) < 2:
        emit({"event": "error", "path": "", "message": "missing operation"})
        return 2
    args = operation_args(argv)
    op = argv[1]
    sources = (args.get("src") or []) + (args.get("sources") or [])
    # --src can be passed as a single path or repeated; accept colon-free paths
    dest = os.path.abspath(os.path.expanduser(args.get("dest", ""))) if args.get("dest") else ""

    if op == "preflight":
        conflicts = []
        for src in sources:
            src = os.path.abspath(os.path.expanduser(src))
            name = os.path.basename(src.rstrip("/"))
            target = os.path.join(dest, name)
            if os.path.lexists(target):
                conflicts.append({"src": src, "target": target})
        sys.stdout.write(json.dumps({"conflicts": conflicts}) + "\n")
        return 0

    if op == "capture-trash":
        out = []
        for path in sources:
            info = path
            if path.endswith("/.Trash-1000/info") or path.endswith(".trashinfo"):
                info = path
            out.append({"event": "capture", "path": path})
        sys.stdout.write(json.dumps(out) + "\n")
        return 0

    if op == "mkdir":
        name = args.get("name", "")
        if not valid_name(name):
            emit({"event": "error", "path": dest, "message": "Invalid folder name"})
            return 1
        target = os.path.join(dest, name)
        try:
            if os.path.lexists(target):
                emit({"event": "error", "path": target, "message": "Already exists"})
                return 1
            os.makedirs(target, exist_ok=False)
            emit({"event": "done", "done": 1, "total": 1, "errors": [], "path": target})
            return 0
        except OSError as exc:
            emit({"event": "error", "path": target, "message": str(exc)})
            return 1

    if op == "newdoc":
        template = os.path.abspath(os.path.expanduser(args.get("template", "")))
        name = args.get("name", os.path.basename(template))
        if not valid_name(name):
            emit({"event": "error", "path": dest, "message": "Invalid file name"})
            return 1
        target = os.path.join(dest, name)
        try:
            if os.path.lexists(target):
                emit({"event": "error", "path": target, "message": "Already exists"})
                return 1
            shutil.copy2(template, target)
            emit({"event": "done", "done": 1, "total": 1, "errors": [], "path": target})
            return 0
        except OSError as exc:
            emit({"event": "error", "path": target, "message": str(exc)})
            return 1

    if op == "rename":
        src = sources[0] if sources else os.path.abspath(os.path.expanduser(args.get("src", "")))
        src = os.path.abspath(os.path.expanduser(src))
        name = args.get("name", "")
        if not valid_name(name):
            emit({"event": "error", "path": src, "message": "Invalid name"})
            return 1
        target = os.path.join(os.path.dirname(src), name)
        if target == src:
            emit({"event": "done", "done": 1, "total": 1, "errors": []})
            return 0
        if os.path.lexists(target):
            if args.get("policy") == "replace":
                try:
                    remove_target(target)
                except OSError as exc:
                    emit({"event": "error", "path": target, "message": str(exc)})
                    return 1
            else:
                emit({"event": "error", "path": target, "message": "A file with that name already exists"})
                return 1
        try:
            os.rename(src, target)
            emit({"event": "done", "done": 1, "total": 1, "errors": [], "path": target})
            return 0
        except OSError as exc:
            emit({"event": "error", "path": src, "message": str(exc)})
            return 1

    if op == "link":
        src = os.path.abspath(os.path.expanduser(sources[0] if sources else args.get("src", "")))
        link_dir = dest if dest else os.path.dirname(src)
        name = args.get("name") or ("Link to " + os.path.basename(src.rstrip("/")))
        target = os.path.join(link_dir, name)
        if os.path.lexists(target):
            target = unique_target(link_dir, name)
        try:
            os.symlink(src, target)
            emit({"event": "done", "done": 1, "total": 1, "errors": [], "path": target})
            return 0
        except OSError as exc:
            emit({"event": "error", "path": target, "message": str(exc)})
            return 1

    if op == "chmod":
        mode_text = args.get("mode", "644")
        try:
            mode = int(mode_text, 8)
        except ValueError:
            emit({"event": "error", "path": sources[0] if sources else "", "message": "Invalid mode"})
            return 1
        errors = []
        for src in sources:
            try:
                os.chmod(src, mode)
            except OSError as exc:
                errors.append({"path": src, "message": str(exc)})
                emit({"event": "error", "path": src, "message": str(exc)})
        emit({"event": "done", "done": len(sources), "total": len(sources), "errors": errors})
        return 0 if not errors else 1

    if op in ("trash", "delete"):
        total = len(sources)
        errors = []
        for index, src in enumerate(sources):
            emit({"event": "progress", "current": os.path.basename(src), "done": index, "total": total,
                  "bytesDone": 0, "bytesTotal": 0})
            try:
                if op == "trash":
                    proc = subprocess.run(["gio", "trash", src], capture_output=True, text=True, timeout=60)
                    if proc.returncode != 0:
                        raise OSError((proc.stderr or proc.stdout or "gio trash failed").strip())
                else:
                    remove_target(src)
            except OSError as exc:
                errors.append({"path": src, "message": str(exc)})
                emit({"event": "error", "path": src, "message": str(exc)})
        emit({"event": "done", "done": total - len(errors), "total": total, "errors": errors})
        return 0 if not errors else 1

    if op == "restore":
        errors = []
        for src in sources:
            try:
                proc = subprocess.run(["gio", "trash", "--restore", src], capture_output=True, text=True, timeout=60)
                if proc.returncode != 0:
                    raise OSError((proc.stderr or proc.stdout or "gio trash --restore failed").strip())
            except OSError as exc:
                errors.append({"path": src, "message": str(exc)})
                emit({"event": "error", "path": src, "message": str(exc)})
        emit({"event": "done", "done": len(sources) - len(errors), "total": len(sources), "errors": errors})
        return 0 if not errors else 1

    if op in ("copy", "move"):
        if not dest:
            emit({"event": "error", "path": "", "message": "missing destination"})
            return 1
        policy = args.get("policy", "replace")
        # Filter out copying a directory onto itself.
        filtered = []
        for src in sources:
            src_abs = os.path.abspath(os.path.expanduser(src))
            if op == "copy" and (dest == src_abs or dest.startswith(src_abs.rstrip("/") + "/")):
                emit({"event": "error", "path": src_abs, "message": "Cannot copy a folder into itself"})
                continue
            filtered.append(src_abs)
        total = len(filtered)
        bytes_total = sum(path_size(p) for p in filtered)
        state = {"done": 0, "total": total, "bytesDone": 0, "bytesTotal": bytes_total, "current": ""}
        errors = []
        for index, src in enumerate(filtered):
            try:
                if not os.path.lexists(src):
                    raise OSError("File no longer exists")
                target, action = resolve_target(dest, src, policy)
                state["current"] = os.path.basename(src.rstrip("/"))
                if action == "skip":
                    state["done"] = index + 1
                    emit_progress(state)
                    continue
                if action == "replace":
                    emit({"event": "conflict", "path": target, "policy": policy})
                    remove_target(target)
                if op == "copy":
                    copy_one(src, target, state)
                else:
                    try:
                        shutil.move(src, target)
                    except shutil.Error as exc:
                        raise OSError(str(exc))
            except OSError as exc:
                errors.append({"path": src, "message": str(exc)})
                emit({"event": "error", "path": src, "message": str(exc)})
            state["done"] = index + 1
            emit_progress(state)
        emit({"event": "done", "done": total - len(errors), "total": total, "errors": errors})
        return 0 if not errors else 1

    if op == "compress":
        archive = os.path.abspath(os.path.expanduser(args.get("archive", "")))
        fmt = args.get("format", "zip")
        if not archive or not sources:
            emit({"event": "error", "path": "", "message": "missing archive or sources"})
            return 1
        base = [os.path.basename(s.rstrip("/")) for s in sources]
        if fmt == "7z":
            cmd = ["7z", "a", "-y", archive] + [os.path.basename(s.rstrip("/")) for s in sources]
        else:
            cmd = ["bsdtar", "-acf", archive, "-C", os.path.dirname(os.path.abspath(sources[0])) if len(sources) == 1 else "/"]
            if len(sources) == 1:
                cmd += base
            else:
                cmd = ["bsdtar", "-acf", archive] + sources
        emit({"event": "progress", "current": os.path.basename(archive), "done": 0, "total": 1,
              "bytesDone": 0, "bytesTotal": 0})
        try:
            proc = subprocess.run(cmd, capture_output=True, text=True, timeout=3600)
            if proc.returncode != 0:
                raise OSError((proc.stderr or proc.stdout or "compression failed").strip())
            emit({"event": "done", "done": 1, "total": 1, "errors": [], "path": archive})
            return 0
        except (OSError, subprocess.SubprocessError) as exc:
            emit({"event": "error", "path": archive, "message": str(exc)})
            emit({"event": "done", "done": 0, "total": 1, "errors": [{"path": archive, "message": str(exc)}]})
            return 1

    if op == "extract":
        archive = os.path.abspath(os.path.expanduser(args.get("archive", "")))
        target_dir = dest or os.path.dirname(archive)
        subfolder = "subfolder" in args.get("_flags", [])
        if subfolder:
            stem = os.path.basename(archive)
            for suffix in (".tar.zst", ".tar.xz", ".tar.gz", ".tar.bz2", ".zip", ".7z", ".tar"):
                if stem.lower().endswith(suffix):
                    stem = stem[:-len(suffix)]
                    break
            target_dir = os.path.join(target_dir, stem)
        try:
            os.makedirs(target_dir, exist_ok=True)
            emit({"event": "progress", "current": os.path.basename(archive), "done": 0, "total": 1,
                  "bytesDone": 0, "bytesTotal": 0})
            if archive.lower().endswith(".7z") and shutil.which("7z"):
                cmd = ["7z", "x", "-y", "-o" + target_dir, archive]
            elif archive.lower().endswith(".zip") and shutil.which("unzip"):
                cmd = ["unzip", "-o", archive, "-d", target_dir]
            else:
                cmd = ["bsdtar", "-xf", archive, "-C", target_dir]
            proc = subprocess.run(cmd, capture_output=True, text=True, timeout=3600)
            if proc.returncode != 0:
                raise OSError((proc.stderr or proc.stdout or "extraction failed").strip())
            emit({"event": "done", "done": 1, "total": 1, "errors": [], "path": target_dir})
            return 0
        except (OSError, subprocess.SubprocessError) as exc:
            emit({"event": "error", "path": archive, "message": str(exc)})
            emit({"event": "done", "done": 0, "total": 1, "errors": [{"path": archive, "message": str(exc)}]})
            return 1

    emit({"event": "error", "path": "", "message": "unsupported operation: %s" % op})
    return 2


def valid_name(name):
    return bool(name) and "/" not in name and name not in (".", "..") and "\0" not in name


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except BrokenPipeError:
        sys.exit(0)
    except KeyboardInterrupt:
        emit({"event": "error", "path": "", "message": "Cancelled"})
        sys.exit(130)

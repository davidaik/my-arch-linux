#!/usr/bin/env python3
"""files-props.py — properties helper for the Files surface.

Phase 12 (FILES-40; D-272). Prints one JSON object for one or more paths with
recursive size, file/folder counts, dates, owner/group and permissions:

    {"paths": [...], "totalSize": 123, "totalFiles": 3, "totalDirs": 1,
     "items": [{...}]}
"""

import grp
import json
import os
import pwd
import stat
import sys


def owner_name(uid):
    try:
        return pwd.getpwuid(uid).pw_name
    except (KeyError, OverflowError):
        return str(uid)


def group_name(gid):
    try:
        return grp.getgrgid(gid).gr_name
    except (KeyError, OverflowError):
        return str(gid)


def walk_stats(path, seen=None):
    total = 0
    files = 0
    dirs = 0
    if seen is None:
        seen = set()
    try:
        st = os.lstat(path)
    except OSError:
        return 0, 0, 0
    if stat.S_ISLNK(st.st_mode):
        return 0, 0, 0
    if stat.S_ISREG(st.st_mode):
        return st.st_size, 1, 0
    if stat.S_ISDIR(st.st_mode):
        try:
            real = os.path.realpath(path)
            if real in seen:
                return 0, 0, 1
            seen.add(real)
            dirs += 1
            for root, dirnames, filenames in os.walk(path, followlinks=False):
                for name in filenames:
                    fp = os.path.join(root, name)
                    try:
                        fst = os.lstat(fp)
                        if stat.S_ISREG(fst.st_mode):
                            total += fst.st_size
                            files += 1
                    except OSError:
                        pass
                for name in dirnames:
                    dp = os.path.join(root, name)
                    if not os.path.islink(dp):
                        dirs += 1
        except OSError:
            pass
    return total, files, dirs


def item_for(path):
    path = os.path.abspath(path)
    try:
        st = os.lstat(path)
    except OSError as exc:
        return {"path": path, "name": os.path.basename(path), "error": str(exc)}
    is_link = stat.S_ISLNK(st.st_mode)
    try:
        real = os.stat(path)
    except OSError:
        real = st
    is_dir = stat.S_ISDIR(real.st_mode)
    size, files, dirs = walk_stats(path) if is_dir else (real.st_size, 1, 0)
    return {
        "path": path,
        "name": os.path.basename(path.rstrip("/")) or "/",
        "kind": "dir" if is_dir else "file",
        "size": size,
        "apparentSize": real.st_size,
        "fileCount": files,
        "dirCount": dirs,
        "modified": real.st_mtime,
        "accessed": real.st_atime,
        "created": getattr(real, "st_birthtime", real.st_ctime),
        "owner": owner_name(real.st_uid),
        "group": group_name(real.st_gid),
        "permissions": stat.filemode(real.st_mode),
        "mode": stat.S_IMODE(real.st_mode),
        "link": is_link,
        "target": os.readlink(path) if is_link else "",
    }


def main(argv):
    paths = [a for a in argv[1:] if not a.startswith("-")]
    items = [item_for(p) for p in paths]
    result = {
        "paths": paths,
        "totalSize": sum(i.get("size", 0) for i in items),
        "totalFiles": sum(i.get("fileCount", 0) for i in items),
        "totalDirs": sum(i.get("dirCount", 0) for i in items),
        "items": items,
    }
    sys.stdout.write(json.dumps(result, ensure_ascii=False) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

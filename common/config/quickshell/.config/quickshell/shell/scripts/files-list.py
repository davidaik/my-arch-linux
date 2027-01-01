#!/usr/bin/env python3
"""files-list.py — one-shot listing helper for the Files surface.

Phase 12 (FILES-10…FILES-15, FILES-20, FILES-70; D-247…D-286). Runs only
while the Files window is open (launched through Quickshell Process) and prints
one JSON object to stdout:

    {"path": "<what was listed>", "error": null, "entries": [ ... ]}

Entry fields: name, path, kind ("dir" | "file" | "volume" | "mtp" | "place"),
size (bytes), modified/accessed/created (epoch seconds), mime, permissions,
owner, group, hidden, link, target, missing, original, deleted, device,
mountpoint, mounted, fstype, icon, source.

Modes:
  files-list.py [--hidden] <directory>     directory listing
  files-list.py --recent                   ~/.local/share/recently-used.xbel
  files-list.py --trash                    Trash view (gio list trash:// with a
                                           .trashinfo fallback)
  files-list.py --devices                  lsblk volumes + MTP devices
  files-list.py --places                   Home + XDG user directories
  files-list.py --scripts                  ~/.local/share/files/scripts
  files-list.py --paths <path>...          stat the given paths (Starred)
"""

import errno
import grp
import json
import mimetypes
import os
import pwd
import stat
import subprocess
import sys
import urllib.parse
import xml.etree.ElementTree as ET


def filemode(mode):
    return stat.filemode(mode)


def kind_for(path, st):
    if stat.S_ISDIR(st.st_mode):
        return "dir"
    return "file"


def entry_for(path, name=None, include_mime=True):
    """Build one listing entry; never raises for a vanished/permission path."""
    name = name if name is not None else os.path.basename(path.rstrip("/")) or "/"
    try:
        st = os.lstat(path)
    except OSError as exc:
        return {
            "name": name,
            "path": path,
            "kind": "file",
            "size": 0,
            "modified": 0,
            "accessed": 0,
            "created": 0,
            "mime": "inode/x-empty",
            "permissions": "",
            "owner": "",
            "group": "",
            "hidden": name.startswith("."),
            "link": False,
            "target": "",
            "missing": True,
            "error": exc.strerror or str(exc),
        }
    is_link = stat.S_ISLNK(st.st_mode)
    target = ""
    try:
        real_st = os.stat(path) if is_link else st
    except OSError:
        real_st = st
    if is_link:
        try:
            target = os.readlink(path)
        except OSError:
            target = ""
    kind = kind_for(path, real_st)
    if include_mime:
        if kind == "dir":
            mime = "inode/directory"
        else:
            mime = mimetypes.guess_type(path)[0] or "application/octet-stream"
    else:
        mime = "application/octet-stream"
    try:
        owner = pwd.getpwuid(real_st.st_uid).pw_name
    except (KeyError, OverflowError):
        owner = str(real_st.st_uid)
    try:
        group = grp.getgrgid(real_st.st_gid).gr_name
    except (KeyError, OverflowError):
        group = str(real_st.st_gid)
    created = getattr(real_st, "st_birthtime", real_st.st_ctime)
    return {
        "name": name,
        "path": path,
        "kind": kind,
        "size": 0 if kind == "dir" else int(real_st.st_size),
        "modified": float(real_st.st_mtime),
        "accessed": float(real_st.st_atime),
        "created": float(created),
        "mime": mime,
        "permissions": filemode(real_st.st_mode),
        "owner": owner,
        "group": group,
        "hidden": name.startswith("."),
        "link": is_link,
        "target": target,
        "missing": False,
    }


def expand_user_dir(value):
    value = value.strip().strip('"')
    value = value.replace("$HOME", os.path.expanduser("~"))
    return os.path.normpath(value)


def list_directory(path, show_hidden):
    entries = []
    try:
        with os.scandir(path) as it:
            for item in it:
                if not show_hidden and item.name.startswith("."):
                    continue
                entries.append(entry_for(item.path, item.name))
        return entries, None
    except OSError as exc:
        if exc.errno == errno.EACCES:
            return [], "Permission denied: %s" % path
        return [], exc.strerror or str(exc)


def list_recent():
    xbel = os.path.expanduser("~/.local/share/recently-used.xbel")
    entries = []
    seen = set()
    try:
        tree = ET.parse(xbel)
    except (OSError, ET.ParseError):
        return entries
    for bookmark in tree.getroot().iter("bookmark"):
        href = bookmark.get("href", "")
        if not href.startswith("file://"):
            continue
        path = urllib.parse.unquote(urllib.parse.urlparse(href).path)
        if path in seen:
            continue
        seen.add(path)
        item = entry_for(path)
        title = bookmark.find("title")
        if title is not None and title.text:
            item["title"] = title.text
        item["original"] = path
        entries.append(item)
    # Most recent first — the xbel order is not guaranteed.
    entries.sort(key=lambda e: e.get("modified", 0), reverse=True)
    return entries[:300]


def trash_info_for(info_path):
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
    return original, deleted


def list_trash():
    data_dir = os.path.join(os.path.expanduser("~"), ".local", "share", "Trash")
    files_dir = os.path.join(data_dir, "files")
    info_dir = os.path.join(data_dir, "info")
    entries = []
    uris = []
    # FILES-13: gio list trash:// first, falling back to reading the .trashinfo
    # files directly.
    try:
        out = subprocess.run(
            ["gio", "list", "-d", "trash://"],
            capture_output=True, text=True, timeout=5, check=False,
        )
        if out.returncode == 0:
            for line in out.stdout.splitlines():
                line = line.strip()
                if line:
                    uris.append(line)
    except (OSError, subprocess.SubprocessError):
        uris = []
    seen = set()
    for uri in uris:
        path = urllib.parse.unquote(urllib.parse.urlparse(uri).path)
        if not path.startswith(files_dir.rstrip("/")):
            local = os.path.join(files_dir, os.path.basename(path))
        else:
            local = path
        name = os.path.basename(local)
        if local in seen:
            continue
        seen.add(local)
        original, deleted = trash_info_for(os.path.join(info_dir, name + ".trashinfo"))
        item = entry_for(local, name)
        item["original"] = original
        item["deleted"] = deleted
        entries.append(item)
    if not entries and os.path.isdir(info_dir):
        for info_name in sorted(os.listdir(info_dir)):
            if not info_name.endswith(".trashinfo"):
                continue
            base = info_name[:-len(".trashinfo")]
            local = os.path.join(files_dir, base)
            original, deleted = trash_info_for(os.path.join(info_dir, info_name))
            item = entry_for(local, base)
            item["original"] = original
            item["deleted"] = deleted
            entries.append(item)
    return entries


def list_places():
    entries = [{
        "name": "Home",
        "path": os.path.expanduser("~"),
        "kind": "place",
        "icon": "home",
        "hidden": False,
        "size": 0,
        "modified": 0,
        "accessed": 0,
        "created": 0,
        "mime": "inode/directory",
        "permissions": "",
        "owner": "",
        "group": "",
        "link": False,
        "target": "",
        "missing": False,
    }]
    dirs_file = os.path.expanduser("~/.config/user-dirs.dirs")
    names = [
        ("XDG_DESKTOP_DIR", "Desktop", "desktop_windows"),
        ("XDG_DOCUMENTS_DIR", "Documents", "description"),
        ("XDG_DOWNLOAD_DIR", "Downloads", "download"),
        ("XDG_MUSIC_DIR", "Music", "library_music"),
        ("XDG_PICTURES_DIR", "Pictures", "image"),
        ("XDG_VIDEOS_DIR", "Videos", "movie"),
        ("XDG_PUBLICSHARE_DIR", "Public", "folder_shared"),
        ("XDG_TEMPLATES_DIR", "Templates", "dashboard"),
    ]
    values = {}
    try:
        with open(dirs_file, "r", encoding="utf-8", errors="replace") as fh:
            for line in fh:
                line = line.strip()
                if line.startswith("XDG_") and "=" in line:
                    key, _, val = line.partition("=")
                    values[key.strip()] = expand_user_dir(val)
    except OSError:
        pass
    home = os.path.expanduser("~")
    for key, label, icon in names:
        path = values.get(key, os.path.join(home, label))
        if not path or path == home or not os.path.isdir(path):
            continue
        entries.append({
            "name": label,
            "path": path,
            "kind": "place",
            "icon": icon,
            "hidden": False,
            "size": 0,
            "modified": 0,
            "accessed": 0,
            "created": 0,
            "mime": "inode/directory",
            "permissions": "",
            "owner": "",
            "group": "",
            "link": False,
            "target": "",
            "missing": False,
        })
    return entries


def list_mtp():
    """MTP devices over USB via gvfs-mtp (FILES-70, D-254)."""
    entries = []
    seen = set()
    # GVFS FUSE mount points for connected phones.
    gvfs_dirs = []
    runtime = os.environ.get("XDG_RUNTIME_DIR") or "/run/user/%d" % os.getuid()
    gvfs_dirs.append(os.path.join(runtime, "gvfs"))
    gvfs_dirs.append(os.path.expanduser("~/.gvfs"))
    for gvfs_dir in gvfs_dirs:
        try:
            names = os.listdir(gvfs_dir)
        except OSError:
            continue
        for name in names:
            if not name.startswith("mtp:"):
                continue
            rest = name[len("mtp:"):]
            host = rest[len("host="):] if rest.startswith("host=") else rest
            host = urllib.parse.unquote(host)
            uri = "mtp://%s/" % host
            if uri in seen:
                continue
            seen.add(uri)
            display = host.replace("_", " ")
            entries.append({
                "name": display or "MTP device",
                "path": uri,
                "kind": "mtp",
                "icon": "smartphone",
                "size": 0,
                "modified": 0,
                "accessed": 0,
                "created": 0,
                "mime": "inode/directory",
                "permissions": "",
                "owner": "",
                "group": "",
                "hidden": False,
                "link": False,
                "target": "",
                "missing": False,
                "device": uri,
                "mountpoint": os.path.join(gvfs_dir, name),
                "mounted": True,
            })
    if entries:
        return entries
    # Fallback: ask gio for the MTP root (works once a device is exported).
    try:
        out = subprocess.run(
            ["gio", "list", "-a", "standard::name", "mtp://"],
            capture_output=True, text=True, timeout=4, check=False,
        )
        if out.returncode == 0:
            for line in out.stdout.splitlines():
                line = line.strip()
                if not line or line.startswith("Attribute"):
                    continue
                uri = line if line.startswith("mtp://") else "mtp://%s/" % line
                if uri in seen:
                    continue
                seen.add(uri)
                entries.append({
                    "name": line.replace("_", " "),
                    "path": uri,
                    "kind": "mtp",
                    "icon": "smartphone",
                    "size": 0,
                    "modified": 0,
                    "accessed": 0,
                    "created": 0,
                    "mime": "inode/directory",
                    "permissions": "",
                    "owner": "",
                    "group": "",
                    "hidden": False,
                    "link": False,
                    "target": "",
                    "missing": False,
                    "device": uri,
                    "mountpoint": "",
                    "mounted": True,
                })
    except (OSError, subprocess.SubprocessError):
        pass
    return entries


def disk_space(mount):
    """(total, free) bytes of a mounted volume, (0, 0) when unknown.

    Free space is rounded down to 100 MB so the 4 s device poll returns an
    identical listing between small writes (no sidebar rebuild, D-294)."""
    if not mount:
        return 0, 0
    try:
        st = os.statvfs(mount)
    except OSError:
        return 0, 0
    step = 100 * 1000 * 1000
    return st.f_blocks * st.f_frsize, st.f_bavail * st.f_frsize // step * step


def list_devices():
    entries = []
    try:
        out = subprocess.run(
            ["lsblk", "--json", "--bytes", "-o",
             "NAME,KNAME,PATH,LABEL,UUID,FSTYPE,SIZE,MOUNTPOINT,TYPE,RM,HOTPLUG,TRAN,MODEL"],
            capture_output=True, text=True, timeout=5, check=False,
        )
        data = json.loads(out.stdout or "{}") if out.returncode == 0 else {}
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
        data = {}

    def walk(nodes):
        for node in nodes or []:
            node_type = node.get("type", "")
            kname = node.get("kname") or node.get("name", "")
            path = node.get("path") or ("/dev/" + str(kname))
            fs = node.get("fstype") or ""
            mount = node.get("mountpoint") or ""
            # Swap and boot partitions are not places to browse.
            if fs == "swap" or mount in ("[SWAP]", "/boot", "/boot/efi", "/efi"):
                walk(node.get("children"))
                continue
            if node_type in ("part", "fs") or (node_type == "disk" and fs and not node.get("children")):
                if node_type == "part" or fs or node.get("rm"):
                    label = node.get("label") or node.get("model") or kname
                    if mount == "/" and not node.get("label"):
                        label = "System"
                    size = int(node.get("size") or 0)
                    total, free = disk_space(mount)
                    entries.append({
                        "name": str(label).strip(),
                        "path": path,
                        "kind": "volume",
                        "device": path,
                        "mountpoint": mount,
                        "mounted": bool(mount),
                        "fstype": fs,
                        "size": size,
                        "total": total,
                        "free": free,
                        "modified": 0,
                        "accessed": 0,
                        "created": 0,
                        "mime": "inode/directory",
                        "permissions": "",
                        "owner": "",
                        "group": "",
                        "hidden": False,
                        "link": False,
                        "target": "",
                        "missing": False,
                        "removable": bool(node.get("rm") or node.get("hotplug")),
                        "icon": "usb" if (node.get("rm") or node.get("hotplug")) else "storage",
                    })
            walk(node.get("children"))
    walk(data.get("blockdevices"))
    entries.extend(list_mtp())
    return entries


def list_scripts():
    scripts_dir = os.path.expanduser("~/.local/share/files/scripts")
    entries = []
    try:
        names = sorted(os.listdir(scripts_dir))
    except OSError:
        return entries
    for name in names:
        path = os.path.join(scripts_dir, name)
        if not os.path.isfile(path) or not os.access(path, os.X_OK):
            continue
        item = entry_for(path, name)
        item["icon"] = "terminal"
        entries.append(item)
    return entries


def main(argv):
    show_hidden = False
    mode = "dir"
    paths = []
    for arg in argv[1:]:
        if arg == "--hidden":
            show_hidden = True
        elif arg == "--recent":
            mode = "recent"
        elif arg == "--trash":
            mode = "trash"
        elif arg == "--devices":
            mode = "devices"
        elif arg == "--places":
            mode = "places"
        elif arg == "--scripts":
            mode = "scripts"
        elif arg == "--paths":
            mode = "paths"
        elif arg in ("-h", "--help"):
            print(__doc__)
            return 0
        else:
            paths.append(arg)

    if mode == "recent":
        result = {"path": "recent", "error": None, "entries": list_recent()}
    elif mode == "trash":
        result = {"path": "trash", "error": None, "entries": list_trash()}
    elif mode == "devices":
        result = {"path": "devices", "error": None, "entries": list_devices()}
    elif mode == "places":
        result = {"path": "places", "error": None, "entries": list_places()}
    elif mode == "scripts":
        result = {"path": "scripts", "error": None, "entries": list_scripts()}
    elif mode == "paths":
        result = {"path": "starred", "error": None, "entries": [
            entry_for(os.path.abspath(os.path.expanduser(p))) for p in paths
        ]}
    else:
        target = paths[0] if paths else os.path.expanduser("~")
        target = os.path.abspath(os.path.expanduser(target))
        entries, error = list_directory(target, show_hidden)
        result = {"path": target, "error": error, "entries": entries}
    sys.stdout.write(json.dumps(result, ensure_ascii=False))
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except BrokenPipeError:
        sys.exit(0)

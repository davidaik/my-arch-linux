#!/usr/bin/env python3
"""files-dbus.py — org.freedesktop.FileManager1 helper (FILES-62, D-284).

Owns org.freedesktop.FileManager1 on the session bus and forwards ShowItems,
ShowFolders, Open and ShowItemProperties to files-open.sh with the first local
path (other URIs are passed after it when they decode to local paths). A small
systemd user unit in the `files` stow package keeps it running with the session;
it exits when the session bus goes away, so it is not a file-service daemon
(D-67: no indexer or watcher).
"""

import os
import subprocess
import sys
import urllib.parse

import gi

gi.require_version("Gio", "2.0")

from gi.repository import Gio, GLib  # noqa: E402

XML = """
<node>
  <interface name='org.freedesktop.FileManager1'>
    <method name='ShowItems'>
      <arg type='as' name='URIs' direction='in'/>
      <arg type='s' name='StartupId' direction='in'/>
    </method>
    <method name='ShowFolders'>
      <arg type='as' name='URIs' direction='in'/>
      <arg type='s' name='StartupId' direction='in'/>
    </method>
    <method name='ShowItemProperties'>
      <arg type='as' name='URIs' direction='in'/>
      <arg type='s' name='StartupId' direction='in'/>
    </method>
    <method name='Open'>
      <arg type='as' name='URIs' direction='in'/>
      <arg type='s' name='StartupId' direction='in'/>
    </method>
  </interface>
</node>
"""

SCRIPT = os.path.expanduser("~/.local/bin/files-open.sh")


def uri_to_path(uri):
    if not uri:
        return ""
    if uri.startswith("file://"):
        parsed = urllib.parse.urlparse(uri)
        return urllib.parse.unquote(parsed.path)
    if "://" in uri:
        return uri
    return uri


def open_paths(uris):
    paths = [uri_to_path(u) for u in (uris or [])]
    paths = [p for p in paths if p]
    if not paths:
        paths = [os.path.expanduser("~")]
    try:
        subprocess.Popen(["bash", SCRIPT] + paths,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
    except OSError:
        pass


def on_method_call(connection, sender, object_path, interface_name, method_name,
                   parameters, invocation):
    try:
        args = parameters.unpack()
        uris = args[0] if args else []
        open_paths(uris)
    except Exception:  # noqa: BLE001 - the service must never crash the session
        pass
    invocation.return_value(None)


def on_bus_acquired(connection, name):
    node = Gio.DBusNodeInfo.new_for_xml(XML)
    iface = node.lookup_interface("org.freedesktop.FileManager1")
    connection.register_object(
        "/org/freedesktop/FileManager1", iface, on_method_call, None, None
    )


def on_name_lost(connection, name):
    print("files-dbus: lost org.freedesktop.FileManager1", file=sys.stderr)
    os._exit(1)


def main():
    Gio.bus_own_name(
        Gio.BusType.SESSION,
        "org.freedesktop.FileManager1",
        Gio.BusNameOwnerFlags.NONE,
        on_bus_acquired,
        None,
        on_name_lost,
    )
    loop = GLib.MainLoop()
    try:
        loop.run()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())

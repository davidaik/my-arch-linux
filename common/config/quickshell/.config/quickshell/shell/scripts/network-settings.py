#!/usr/bin/env python3
"""network-settings.py — NetworkManager profiles for Settings > Connections.

CONN-1…5, D-341. Uses libnm (python-gobject, networkmanager).

    watch       prints one JSON line with the active connections and saved
                profiles, and another one whenever something changes
    <command>   reads one JSON line from stdin and prints one JSON result
                {"ok": bool, "code": str}:
      set       {uuid, autoconnect?, metered?}
      address   {uuid, method, address, prefix, gateway, dns, mac}
      password  {uuid, password}
      hidden    {ssid, security, password}
      forget    {uuid}

Passwords only arrive on stdin, never in the arguments, which other processes
can read. `address` and `password` reconnect a profile that is in use; when the
connection does not come back, the old settings are restored ("reverted").
"""

import ipaddress
import json
import os
import signal
import subprocess
import sys
import time
import warnings

import gi

gi.require_version("NM", "1.0")
from gi.repository import GLib, NM  # noqa: E402

# libnm marks its blocking calls as deprecated; they are fine in a helper.
warnings.simplefilter("ignore", DeprecationWarning)

ACTIVATE_TIMEOUT = 45
ONLINE_TIMEOUT = 15
ONLINE_HOST = "ping.archlinux.org"  # also NetworkManager's own check
AF_INET, AF_INET6 = 2, 10
WIFI = NM.SETTING_WIRELESS_SETTING_NAME
WIFI_SECURITY = NM.SETTING_WIRELESS_SECURITY_SETTING_NAME
WIRED = NM.SETTING_WIRED_SETTING_NAME
METERED = {"auto": NM.Metered.UNKNOWN, "yes": NM.Metered.YES, "no": NM.Metered.NO}


class Failure(Exception):
    """Carries the result code shown by the page."""


def wait(condition, timeout):
    """Runs the libnm main loop until condition() is true."""
    context = GLib.MainContext.default()
    end = time.monotonic() + timeout
    while not condition():
        if time.monotonic() > end:
            return False
        if not context.iteration(False):
            time.sleep(0.05)
    return True


# --- State -------------------------------------------------------------------

def hardware_setting(connection):
    return connection.get_setting_wireless() or connection.get_setting_wired()


def security_kind(connection):
    security = connection.get_setting_wireless_security()
    if not security:
        return "open"
    management = security.get_key_mgmt()
    if management in ("wpa-psk", "sae"):
        return "psk"
    return "enterprise" if management and management.startswith("wpa-eap") else "other"


def profile_name(connection):
    wireless = connection.get_setting_wireless()
    ssid = wireless.get_ssid() if wireless else None
    return NM.utils_ssid_to_utf8(ssid.get_data()) if ssid else connection.get_id()


def is_listed(connection):
    wireless = connection.get_setting_wireless()
    if wireless:
        return wireless.get_mode() in (None, "", "infrastructure")
    return connection.get_connection_type() == WIRED


def profile_state(connection, active_uuids, visible):
    ip4 = connection.get_setting_ip4_config()
    ip6 = connection.get_setting_ip6_config()
    common = connection.get_setting_connection()
    hardware = hardware_setting(connection)
    addresses = [ip4.get_address(i) for i in range(ip4.get_num_addresses())] if ip4 else []
    dns = [s.get_dns(i) for s in (ip4, ip6) if s for i in range(s.get_num_dns())]
    name = profile_name(connection)
    return {
        "uuid": connection.get_uuid(),
        "name": name,
        "wifi": connection.get_setting_wireless() is not None,
        "active": connection.get_uuid() in active_uuids,
        "inRange": name in visible,
        "security": security_kind(connection),
        "autoconnect": common.get_autoconnect(),
        "metered": next((key for key, value in METERED.items()
                         if value == common.get_metered()), "auto"),
        "mac": (hardware.get_cloned_mac_address() or "") if hardware else "",
        "method": "manual" if ip4 and ip4.get_method() == "manual" else "auto",
        "address": addresses[0].get_address() if addresses else "",
        "prefix": addresses[0].get_prefix() if addresses else 24,
        "gateway": (ip4.get_gateway() or "") if ip4 else "",
        "dns": dns,
    }


def active_state(active):
    connection = active.get_connection()
    device = active.get_devices()[0] if active.get_devices() else None
    ip4, ip6 = active.get_ip4_config(), active.get_ip6_config()
    first = ip4.get_addresses()[0] if ip4 and ip4.get_addresses() else None
    ip6_addresses = [a.get_address() for a in ip6.get_addresses()] if ip6 else []
    ip6_addresses.sort(key=lambda a: a.startswith("fe80"))
    speed, frequency = 0, 0
    if isinstance(device, NM.DeviceWifi):
        speed = device.get_bitrate() // 1000
        point = device.get_active_access_point()
        frequency = point.get_frequency() if point else 0
    elif isinstance(device, NM.DeviceEthernet):
        speed = device.get_speed()
    return {
        "uuid": active.get_uuid(),
        "name": profile_name(connection) if connection else active.get_id(),
        "wifi": isinstance(device, NM.DeviceWifi),
        "address": first.get_address() if first else "",
        "prefix": first.get_prefix() if first else 24,
        "gateway": (ip4.get_gateway() or "") if ip4 else "",
        "dns": list(ip4.get_nameservers() if ip4 else [])
               + list(ip6.get_nameservers() if ip6 else []),
        "address6": ip6_addresses[0] if ip6_addresses else "",
        "mac": (device.get_hw_address() or "") if device else "",
        "speed": speed,
        "frequency": frequency,
    }


def wifi_device(client):
    return next((d for d in client.get_devices() if isinstance(d, NM.DeviceWifi)), None)


def snapshot(client):
    actives = [a for a in client.get_active_connections()
               if a.get_connection_type() in (WIFI, WIRED)]
    uuids = {a.get_uuid() for a in actives}
    device = wifi_device(client)
    visible = {NM.utils_ssid_to_utf8(p.get_ssid().get_data())
               for p in (device.get_access_points() if device else []) if p.get_ssid()}
    saved = [profile_state(c, uuids, visible) for c in client.get_connections() if is_listed(c)]
    # Not by state: a row must not move while its network reconnects.
    saved.sort(key=lambda p: (not p["wifi"], p["name"].lower()))
    return {
        "hasWifi": device is not None,
        "wifiEnabled": client.wireless_get_enabled(),
        "active": [active_state(a) for a in actives
                   if a.get_state() == NM.ActiveConnectionState.ACTIVATED],
        "saved": saved,
    }


def watch():
    client = NM.Client.new(None)
    parent = os.getppid()
    last = ""
    while os.getppid() == parent:
        state = json.dumps(snapshot(client), ensure_ascii=False)
        if state != last:
            last = state
            print(state, flush=True)
        wait(lambda: False, 1)


# --- Changes -----------------------------------------------------------------

def find_profile(client, uuid):
    connection = client.get_connection_by_uuid(uuid)
    if not connection:
        raise Failure("missing")
    return connection


def find_active(client, uuid):
    return next((a for a in client.get_active_connections() if a.get_uuid() == uuid), None)


def commit(connection):
    try:
        connection.commit_changes(True, None)
    except GLib.Error as error:
        print(error.message, file=sys.stderr)
        raise Failure("invalid") from error


def finish(start, finish_name):
    """Runs an async libnm call and returns its result, or None on failure."""
    box = {}

    def done(source, result, *_):
        try:
            box["value"] = getattr(source, finish_name)(result)
        except GLib.Error as error:
            print(error.message, file=sys.stderr)
            box["value"] = None

    start(done)
    wait(lambda: "value" in box, ACTIVATE_TIMEOUT)
    return box.get("value")


def activated(active):
    """Waits until the connection is up; False when it fails."""
    if active is None:
        return False
    states = NM.ActiveConnectionState
    wait(lambda: active.get_state() in (states.ACTIVATED, states.DEACTIVATED), ACTIVATE_TIMEOUT)
    return active.get_state() == states.ACTIVATED


def activate(client, connection, device):
    return activated(finish(
        lambda done: client.activate_connection_async(connection, device, None, None, done),
        "activate_connection_finish"))


def online(client):
    """Internet access and working name lookup, each in its own way fallible."""
    try:
        full = client.check_connectivity(None) == NM.ConnectivityState.FULL
    except GLib.Error:
        full = False
    if not full:
        return False
    try:
        return subprocess.run(["getent", "ahosts", ONLINE_HOST], timeout=6,
                              stdout=subprocess.DEVNULL, check=False).returncode == 0
    except subprocess.TimeoutExpired:
        return False


def comes_online(client):
    end = time.monotonic() + ONLINE_TIMEOUT
    while time.monotonic() < end:
        if online(client):
            return True
        wait(lambda: False, 1)
    return False


def change_and_check(client, connection, change, restore):
    """Saves a change; reconnects and checks it when the profile is in use."""
    active = find_active(client, connection.get_uuid())
    device = active.get_devices()[0] if active and active.get_devices() else None
    was_online = device is not None and online(client)
    change()
    commit(connection)
    if device is None:
        return "saved"
    if activate(client, connection, device) and (not was_online or comes_online(client)):
        return "applied"
    restore()
    commit(connection)
    raise Failure("reverted" if activate(client, connection, device) else "offline")


def set_options(client, data):
    connection = find_profile(client, data["uuid"])
    common = connection.get_setting_connection()
    if "autoconnect" in data:
        common.set_property(NM.SETTING_CONNECTION_AUTOCONNECT, bool(data["autoconnect"]))
    if "metered" in data:
        common.set_property(NM.SETTING_CONNECTION_METERED, int(METERED[data["metered"]]))
    commit(connection)
    active = find_active(client, data["uuid"])
    if "metered" in data and active and active.get_devices():
        device = active.get_devices()[0]
        finish(lambda done: device.reapply_async(None, 0, 0, None, done), "reapply_finish")
    return "saved"


def parse_address(data):
    """Checks the form; the code names the field that is wrong."""
    def ip(value, code, version=None):
        try:
            parsed = ipaddress.ip_address(value)
        except ValueError as error:
            raise Failure(code) from error
        if version and parsed.version != version:
            raise Failure(code)
        return parsed

    servers = [ip(value, "badDns") for value in data.get("dns", [])]
    if data["method"] != "manual":
        return None, servers
    address = ip(data["address"], "badAddress", 4)
    try:
        prefix = int(data["prefix"])
        network = ipaddress.ip_network(f"{address}/{prefix}", strict=False)
    except ValueError as error:
        raise Failure("badPrefix") from error
    if not 1 <= prefix <= 32:
        raise Failure("badPrefix")
    gateway = ip(data["gateway"], "badGateway", 4)
    if gateway not in network or gateway == address:
        raise Failure("badGateway")
    if not servers:
        raise Failure("needDns")
    return (str(address), prefix, str(gateway)), servers


def set_address(client, data):
    manual, servers = parse_address(data)
    connection = find_profile(client, data["uuid"])
    before = NM.SimpleConnection.new_clone(connection)

    def change():
        ip4 = connection.get_setting_ip4_config()
        ip6 = connection.get_setting_ip6_config()
        if ip4 is None:
            ip4 = NM.SettingIP4Config.new()
            connection.add_setting(ip4)
        if ip6 is None:
            ip6 = NM.SettingIP6Config.new()
            ip6.set_property(NM.SETTING_IP_CONFIG_METHOD, "auto")
            connection.add_setting(ip6)
        ip4.set_property(NM.SETTING_IP_CONFIG_GATEWAY, None)
        ip4.clear_addresses()
        if manual:
            ip4.add_address(NM.IPAddress.new(AF_INET, manual[0], manual[1]))
            ip4.set_property(NM.SETTING_IP_CONFIG_GATEWAY, manual[2])
        ip4.set_property(NM.SETTING_IP_CONFIG_METHOD, "manual" if manual else "auto")
        for setting, version in ((ip4, 4), (ip6, 6)):
            setting.clear_dns()
            for server in servers:
                if server.version == version:
                    setting.add_dns(str(server))
            # Otherwise the servers of the router would still be used.
            setting.set_property(NM.SETTING_IP_CONFIG_IGNORE_AUTO_DNS, bool(servers))
        hardware = hardware_setting(connection)
        if hardware:
            hardware.set_property("cloned-mac-address", data.get("mac") or None)

    return change_and_check(client, connection, change,
                            lambda: connection.replace_settings_from_connection(before))


def check_password(password):
    hexadecimal = len(password) == 64 and all(c in "0123456789abcdefABCDEF" for c in password)
    if not hexadecimal and not 8 <= len(password.encode()) <= 63:
        raise Failure("badPassword")


def set_password(client, data):
    check_password(data["password"])
    connection = find_profile(client, data["uuid"])
    security = connection.get_setting_wireless_security()
    if not security:
        raise Failure("missing")
    secrets = connection.get_secrets(WIFI_SECURITY, None).unpack()
    old = secrets.get(WIFI_SECURITY, {}).get("psk")

    def change():
        security.set_property(NM.SETTING_WIRELESS_SECURITY_PSK, data["password"])
        security.set_property(NM.SETTING_WIRELESS_SECURITY_PSK_FLAGS, NM.SettingSecretFlags.NONE)

    return change_and_check(client, connection, change, lambda: security.set_property(
        NM.SETTING_WIRELESS_SECURITY_PSK, old))


def join_hidden(client, data):
    device = wifi_device(client)
    ssid = data["ssid"].encode()
    if not device or not client.wireless_get_enabled():
        raise Failure("noWifi")
    if not 1 <= len(ssid) <= 32:
        raise Failure("badSsid")
    connection = NM.SimpleConnection.new()
    common = NM.SettingConnection.new()
    common.set_property(NM.SETTING_CONNECTION_ID, data["ssid"])
    common.set_property(NM.SETTING_CONNECTION_TYPE, WIFI)
    connection.add_setting(common)
    wireless = NM.SettingWireless.new()
    wireless.set_property(NM.SETTING_WIRELESS_SSID, GLib.Bytes.new(ssid))
    wireless.set_property(NM.SETTING_WIRELESS_HIDDEN, True)
    connection.add_setting(wireless)
    if data["security"] != "open":
        check_password(data["password"])
        security = NM.SettingWirelessSecurity.new()
        security.set_property(NM.SETTING_WIRELESS_SECURITY_KEY_MGMT,
                              "sae" if data["security"] == "sae" else "wpa-psk")
        security.set_property(NM.SETTING_WIRELESS_SECURITY_PSK, data["password"])
        connection.add_setting(security)
    active = finish(
        lambda done: client.add_and_activate_connection_async(connection, device, None, None, done),
        "add_and_activate_connection_finish")
    saved = active.get_connection() if active else None
    if not activated(active):
        if saved:
            saved.delete(None)
        raise Failure("joinFailed")
    return "joined"


def forget(client, data):
    find_profile(client, data["uuid"]).delete(None)
    return "forgotten"


COMMANDS = {"set": set_options, "address": set_address, "password": set_password,
            "hidden": join_hidden, "forget": forget}


def run(command, data):
    try:
        return {"ok": True, "code": COMMANDS[command](NM.Client.new(None), data)}
    except Failure as failure:
        return {"ok": False, "code": str(failure)}
    except GLib.Error as error:
        print(error.message, file=sys.stderr)
        return {"ok": False, "code": "failed"}


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "watch":
        watch()
        return 0
    if command not in COMMANDS:
        print(__doc__, file=sys.stderr)
        return 2
    data = json.loads(sys.stdin.readline())
    # A change continues in its own session when Settings is closed, so that it
    # can still be undone.
    child = os.fork()
    if child:
        return os.waitstatus_to_exitcode(os.waitpid(child, 0)[1])
    os.setsid()
    signal.signal(signal.SIGPIPE, signal.SIG_IGN)
    result = run(command, data)
    try:
        print(json.dumps(result), flush=True)
    except OSError:
        pass
    os._exit(0)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (KeyboardInterrupt, BrokenPipeError):
        sys.exit(0)

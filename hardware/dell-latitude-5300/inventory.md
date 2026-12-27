# Hardware inventory — Dell Latitude 5300

**Status: unverified** — fill the *Value* column on the machine (live ISO or installed system, Phase 1/2). An inventory script will automate this later (`scripts/inventory.sh`, planned — docs first); for now run the commands manually and record the output.

| Field | Value | Check |
| --- | --- | --- |
| Vendor / model | | `cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name` |
| UEFI mode | | `test -d /sys/firmware/efi && echo UEFI \|\| echo BIOS` |
| CPU | | `lscpu \| grep -E 'Vendor ID\|Model name'` |
| Microcode | | `grep -m1 microcode /proc/cpuinfo` |
| GPU | | `lspci -nnk \| grep -A3 -E 'VGA\|3D\|Display'` |
| Wi-Fi chip + driver | | `lspci -nnk \| grep -A3 -i -E 'network\|wireless'` |
| Bluetooth | | `lsusb \| grep -i -E 'bluetooth\|wireless'` |
| Touchscreen | | `libinput list-devices \| grep -i -A4 touch` or `cat /proc/bus/input/devices` |
| Touchpad | | `libinput list-devices \| grep -i -A4 touchpad` |
| Audio controller / codec | | `lspci -nnk \| grep -A5 -i audio`; `dmesg \| grep -i -E 'snd\|sof'` |
| Fingerprint reader | | `lsusb \| grep -i -E 'finger\|goodix\|synaptics'` |
| Battery supply name | | `ls /sys/class/power_supply/` |
| Charge threshold | | `cat /sys/class/power_supply/BAT*/charge_control_end_threshold` (if the file exists) |
| Battery health | | `cat /sys/class/power_supply/BAT*/energy_full*` (full vs design) |
| Suspend mode | | `cat /sys/power/mem_sleep` |
| Backlight device | | `ls /sys/class/backlight/` |
| Internal display output | | `for c in /sys/class/drm/*/status; do echo "$c: $(cat "$c")"; done`; later `hyprctl monitors` |
| External output ports | | same check with a monitor plugged in (record output names) |
| Internal panel mode | | later: `hyprctl monitors` (resolution, refresh) |
| rfkill devices | | `rfkill list` |
| Fn key codes | | `wev` or `libinput debug-events` while pressing volume/mic/brightness keys |

## Notes

- Record the exact names used by the system: battery (`BAT0` vs `BAT1`), outputs (`eDP-1`, `HDMI-A-1`, `DP-1`, …), backlight device, input devices.
- When a row is filled, update the matching status in [README.md](README.md) from *unverified* to the verified value.

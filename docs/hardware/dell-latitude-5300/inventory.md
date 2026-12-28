# Hardware inventory — Dell Latitude 5300

**Status: collected on the device (2026-12-28)** — hardware facts collected on the machine while it was still running the previous OS (Omarchy); Bluetooth re-verified the same day after enabling it in the BIOS. Rows marked *pending* are re-verified on the fresh Arch install during Phase 2. Run `bash hardware/dell-latitude-5300/scripts/inventory.sh` to print the current value behind every row; it also saves a dated copy under `reports/`.

| Field | Value | Check |
| --- | --- | --- |
| Vendor / model | Dell Inc. / Latitude 5300 (product version 05N31T) | `cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name` |
| UEFI mode | UEFI; disk `nvme0n1` (ADATA SX8100NP, 238.5 GB) is GPT | `test -d /sys/firmware/efi && echo UEFI \|\| echo BIOS`; `lsblk -d -o NAME,PTTYPE` |
| CPU | Intel(R) Core(TM) i5-8265U CPU @ 1.60GHz (8 threads; 15 GiB RAM) | `lscpu \| grep -E 'Vendor ID\|Model name'` |
| Microcode | `0x100` with `intel-ucode` installed — *pending* re-verify on fresh install | `grep -m1 microcode /proc/cpuinfo` |
| GPU | Intel WhiskeyLake-U GT2 [UHD Graphics 620] `8086:3ea0` rev 02 — driver `i915` | `lspci -nnk \| grep -A3 -E 'VGA\|3D\|Display'` |
| Wi-Fi chip + driver | Intel Cannon Point-LP CNVi Wireless-AC 9560 `8086:9df0` rev 30 — driver `iwlwifi`; firmware `iwlwifi-9000-pu-b0-jf-b0-*` from `linux-firmware-intel`; interface `wlo1` | `lspci -nnk \| grep -A3 -i -E 'network\|wireless'`; `journalctl -k -b \| grep iwlwifi` |
| Bluetooth | **verified working after enabling Bluetooth in BIOS**: USB `1-10` Intel `8087:0aaa` (USB 2.00), driver `btusb` + `btintel`, firmware `intel/ibt-17-16-1.sfi`/`.ddc` (from `linux-firmware-intel`, revision 0.1 build 201 week 12 2024), adapter `hci0` (address `40:74:E0:DF:EA:5C`, Bluetooth 5.1 / HCI 0x0a), `bluetooth.service` active | `ls /sys/class/bluetooth`; `btmon`/`bluetoothctl show`; `rfkill list`; `journalctl -k -b \| grep -i bluetooth` |
| Touchscreen | `SAPS2101:00 1FD2:8001` — i2c HID (`i2c-SAPS2101:00`), driver `hid-multitouch`, `/dev/input/event4` | `libinput list-devices`; `cat /proc/bus/input/devices`; `ls /sys/bus/hid/devices` |
| Touchpad | `DELL08B7:00 044E:120A Touchpad` — i2c HID, driver `hid-multitouch`, `/dev/input/event6` (plus `Mouse`/`UNKNOWN` HID collections) | `libinput list-devices`; `ls /sys/bus/hid/devices` |
| Audio controller / codec | Intel Cannon Point-LP HDA controller `8086:9dc8` rev 30 — codec **Realtek ALC3254** (ALC295 family, subsystem `102808b7`); driver `snd_hda_intel` (HDA Intel PCH, card 0); SOF modules present but not bound; PCM pcm0c/pcm0p + HDMI pcm3p/7p/8p | `lspci -nnk \| grep -A5 -i audio`; `cat /proc/asound/cards`; `cat /proc/asound/card*/codec*` |
| Fingerprint reader | **not present** — no USB device or fingerprint driver; HW-DELL5300-8 N/A (D-68) | `lsusb \| grep -i -E 'finger\|goodix\|synaptics'`; `/sys/bus/usb/devices` |
| Battery supply name | `BAT0` (BYD, DELL N2K6294, Li-ion); also `AC` and `ucsi-source-psy-USBC000:001` | `ls /sys/class/power_supply/` |
| Charge threshold | **supported**: `charge_control_end_threshold` = 90 and `charge_control_start_threshold` = 50 at check; policy end = 80 only (D-64) | `cat /sys/class/power_supply/BAT0/charge_control_*_threshold` |
| Battery health | `charge_full` 1,424,000 µAh vs `charge_full_design` 2,500,000 µAh ≈ **57%** — **replacement battery purchased (arriving in a few days); re-check health and thresholds after the swap** | `cat /sys/class/power_supply/BAT0/charge_full*` |
| Suspend mode | `[s2idle] deep` — s2idle default, S3 (`deep`) supported; decision s2idle (D-63) | `cat /sys/power/mem_sleep` |
| Backlight device | `intel_backlight` (under `card1-eDP-1`, `max_brightness` 120000); no `acpi_backlight` kernel parameter needed | `ls /sys/class/backlight/` |
| Internal display output | `eDP-1` (connected) | `for c in /sys/class/drm/*/status; do echo "$c: $(cat "$c")"; done`; `hyprctl monitors` |
| External output ports | `DP-1` (USB-C DP), `HDMI-A-1` (HDMI), `HDMI-A-2` — all disconnected at check; default rules cover all three (D-67) | same check with a monitor plugged in |
| Internal panel mode | `eDP-1`: LG Display 13.3" 1920x1080 @ **60 Hz** (preferred) and 48 Hz; scale 1 (D-66) | `hyprctl monitors`; panel EDID |
| rfkill devices | `hci0` + `dell-bluetooth` (Bluetooth) and `dell-wifi` + `phy0` (Wireless LAN) — all unblocked | `rfkill list` |
| Fn key codes | *pending capture* — expected standard XF86 keysyms per [keybinds.md](../../what/keybinds.md) (`XF86AudioLowerVolume`/`RaiseVolume`/`Mute`, `XF86AudioMicMute`, `XF86MonBrightnessDown`/`Up`, `XF86AudioPlay`/`Pause`/`Next`/`Prev`); kernel exposes "Dell WMI hotkeys" (event13), "Intel HID events" (event10) and Video Bus (event8); mic-mute LED `platform::micmute` present | `wev` or `libinput debug-events` while pressing volume/mic/brightness keys |

## Pending verification (Phase 2 on the fresh install)

- Microcode revision after Phase 1 (`intel-ucode` loaded at boot).
- Bluetooth: enabled in the BIOS on 2026-12-28 and verified (see the Bluetooth row) — re-check `rfkill block/unblock bluetooth` and pairing on the fresh install (Phase 3, BLUE-1).
- Audio: actual playback through speakers and headphone jack, microphone recording (HDA + ALC3254, D-61).
- Touchscreen and touchpad interaction in Hyprland (Phase 4).
- Suspend/resume on s2idle and wake sources (lid, keyboard, power button); fallback `deep` if needed (D-63).
- Charge threshold write (`charge_control_end_threshold` = 80) and persistence (Phase 9 service, D-64).
- Battery replacement: arriving in a few days — after fitting it, re-check `BAT0` health (`charge_full` vs `charge_full_design`), the supply name, and that both charge-threshold files still exist (D-64).
- Fn key codes for volume, mic mute and brightness (and brightness via `intel_backlight`).
- External monitor hotplug on `HDMI-A-1` / `DP-1` (Phase 4).

## Notes

- Record the exact names used by the system: battery (`BAT0` vs `BAT1`), outputs (`eDP-1`, `HDMI-A-1`, `DP-1`, …), backlight device, input devices.
- When a row is filled, update the matching status in [README.md](README.md) from *unverified* to the verified value.

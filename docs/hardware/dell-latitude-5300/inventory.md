# Hardware inventory — Dell Latitude 5300

**Status: verified on the fresh Arch install (2026-12-28, kernel 7.3.11-arch1-2)** — Phase 2 acceptance checks passed (`verify-hardware.sh` 21/21, manual checks and audio diagnosis recorded under [`reports/`](reports/README.md)). Run `bash hardware/dell-latitude-5300/scripts/inventory.sh` to print the current value behind every row; it also saves a dated copy under `reports/`.

| Field | Value | Check |
| --- | --- | --- |
| Vendor / model | Dell Inc. / Latitude 5300 (product version 05N31T) | `cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name` |
| UEFI mode | UEFI; disk `nvme0n1` (ADATA SX8100NP, 238.5 GB) is GPT | `test -d /sys/firmware/efi && echo UEFI \|\| echo BIOS`; `lsblk -d -o NAME,PTTYPE` |
| CPU | Intel(R) Core(TM) i5-8265U CPU @ 1.60GHz (8 threads; 15 GiB RAM) | `lscpu \| grep -E 'Vendor ID\|Model name'` |
| Microcode | `0x100` with `intel-ucode` 20261110-1 installed — verified on the fresh install | `grep -m1 microcode /proc/cpuinfo` |
| GPU | Intel WhiskeyLake-U GT2 [UHD Graphics 620] `8086:3ea0` rev 02 — driver `i915` | `lspci -nnk \| grep -A3 -E 'VGA\|3D\|Display'` |
| Wi-Fi chip + driver | Intel Cannon Point-LP CNVi Wireless-AC 9560 `8086:9df0` rev 30 — driver `iwlwifi`; firmware `iwlwifi-9000-pu-b0-jf-b0-*` from `linux-firmware-intel`; interface `wlo1` | `lspci -nnk \| grep -A3 -i -E 'network\|wireless'`; `journalctl -k -b \| grep iwlwifi` |
| Bluetooth | **verified working after enabling Bluetooth in BIOS**: USB `1-10` Intel `8087:0aaa` (USB 2.00), driver `btusb` + `btintel`, firmware `intel/ibt-17-16-1.sfi`/`.ddc` (from `linux-firmware-intel`, revision 0.1 build 201 week 12 2024), adapter `hci0` (address `40:74:E0:DF:EA:5C`, Bluetooth 5.1 / HCI 0x0a), `bluetooth.service` active | `ls /sys/class/bluetooth`; `btmon`/`bluetoothctl show`; `rfkill list`; `journalctl -k -b \| grep -i bluetooth` |
| Touchscreen | `SAPS2101:00 1FD2:8001` — i2c HID `0018:1FD2:8001.0001`, driver `hid-multitouch`, input `SAPS2101:00 1FD2:8001 [event7 mouse0]`; input capture 191 events in 15 s | `libinput list-devices`; `cat /proc/bus/input/devices`; `ls /sys/bus/hid/devices` |
| Touchpad | `DELL08B7:00 044E:120A Touchpad` — i2c HID `0018:044E:120A.0002`, driver `hid-multitouch`, input `DELL08B7:00 044E:120A Touchpad [event9 mouse2]` (plus `Mouse`/`UNKNOWN` HID collections); 544 events in 15 s | `libinput list-devices`; `ls /sys/bus/hid/devices` |
| Audio controller / codec | Intel Cannon Point-LP HDA controller `8086:9dc8` rev 30 — codec **Realtek ALC3254** (ALC295 family, subsystem `102808b7`); driver `snd_hda_intel` (HDA Intel PCH, card 0); SOF not bound; PCM pcm0c/pcm0p + HDMI pcm3p/7p/8p; kernel fixup applied, `line_outs=1 type:speaker`, `hp_outs=1 (0x21)`, `Internal Mic=0x12`, `Headset Mic=0x19`, `Headphone Mic=0x1b`. Speakers, headphone jack and microphone verified (2026-12-28) — no driver quirk needed, but the mixer must be sane: `Master` 100%, `Auto-Mute Mode` Disabled | `lspci -nnk \| grep -A5 -i audio`; `cat /proc/asound/cards`; `cat /proc/asound/card*/codec*`; `bash hardware/dell-latitude-5300/scripts/audio-checks.sh` |
| Fingerprint reader | **not present** — no USB device or fingerprint driver; HW-DELL5300-8 N/A (D-68) | `lsusb \| grep -i -E 'finger\|goodix\|synaptics'`; `/sys/bus/usb/devices` |
| Battery supply name | `BAT0` (BYD, DELL N2K6294, Li-ion); also `AC` and `ucsi-source-psy-USBC000:001` | `ls /sys/class/power_supply/` |
| Charge threshold | **supported and applied**: `charge_control_end_threshold` = 80 (policy D-64), `charge_control_start_threshold` = 50 (firmware default) — verified on the fresh install; persistence is the Phase 9 service | `cat /sys/class/power_supply/BAT0/charge_control_*_threshold` |
| Battery health | `charge_full` 1,424,000 µAh vs `charge_full_design` 2,500,000 µAh ≈ **57%** — **replacement battery purchased (arriving in a few days); re-check health and thresholds after the swap** | `cat /sys/class/power_supply/BAT0/charge_full*` |
| Suspend mode | `[s2idle] deep` — s2idle default, S3 (`deep`) supported; decision s2idle (D-63). Verified 2026-12-28: s2idle suspend/resume (`suspend_stats` 0 → 1, wake via keyboard) and `deep` fallback resume both work | `cat /sys/power/mem_sleep`; `bash hardware/dell-latitude-5300/scripts/manual-checks.sh` |
| Backlight device | `intel_backlight` (under `card1-eDP-1`, `max_brightness` 120000); no `acpi_backlight` kernel parameter needed | `ls /sys/class/backlight/` |
| Internal display output | `eDP-1` (connected) | `for c in /sys/class/drm/*/status; do echo "$c: $(cat "$c")"; done`; `hyprctl monitors` |
| External output ports | `DP-1` (USB-C DP), `HDMI-A-1` (HDMI), `HDMI-A-2` — default rules cover all three (D-67). Hotplug verified on `HDMI-A-1` 2026-12-28 (detected on plug, returned to the pre-plug state on unplug) | same check with a monitor plugged in |
| Internal panel mode | `eDP-1`: LG Display 13.3" 1920x1080 @ **60 Hz** (preferred) and 48 Hz; scale 1 (D-66) | `hyprctl monitors`; panel EDID |
| rfkill devices | `hci0` + `dell-bluetooth` (Bluetooth) and `dell-wifi` + `phy0` (Wireless LAN) — all unblocked | `rfkill list` |
| Fn key codes | **verified 2026-12-28**: `KEY_MUTE` (113), `KEY_VOLUMEDOWN` (114), `KEY_VOLUMEUP` (115) on event3 (keyboard); `KEY_MICMUTE` (248) on event12 (`Dell WMI hotkeys`); `KEY_BRIGHTNESSDOWN` (224), `KEY_BRIGHTNESSUP` (225) on event4 (`Video Bus`). Brightness control via `intel_backlight` verified; mic-mute LED `platform::micmute` present; hotkey devices: Video Bus [event4], Intel HID events [event5], Dell WMI hotkeys [event12] | `libinput debug-events --show-keycodes` (package `libinput-tools`) while pressing volume/mic/brightness keys |

## Remaining follow-ups (after Phase 2)

- Bluetooth pairing/usage and `rfkill block/unblock` toggling on the fresh install (Phase 3, BLUE-1) — closed in Phase 3 (`services-checks.sh`).
- Touchscreen and touchpad interaction in Hyprland incl. tap-to-click and natural scrolling (Phase 4) — closed in Phase 4 (`hyprland-checks.sh`; `eDP-1` 1920x1080@60 scale 1 live, `HDMI-A-1` hotplug right of eDP-1).
- Charge threshold persistence via the power service (Phase 9, D-64).
- Battery replacement (on order): after fitting it, re-check `BAT0` health (`charge_full` vs `charge_full_design`), the supply name, and that both charge-threshold files still exist (D-64).
- Wi-Fi `rfkill block/unblock` toggling and association on the fresh install (Phase 3, NET-1).

## Notes

- Record the exact names used by the system: battery (`BAT0` vs `BAT1`), outputs (`eDP-1`, `HDMI-A-1`, `DP-1`, …), backlight device, input devices.
- When a row is filled, update the matching status in [README.md](README.md) from *unverified* to the verified value.

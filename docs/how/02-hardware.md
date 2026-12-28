# 02 — Hardware enablement (Dell Latitude 5300)

**Roadmap phase:** [Phase 2](../roadmap.md#phase-2--hardware-enablement-dell-latitude-5300)
**Status:** done — verified on the fresh Arch install (2026-12-28, kernel 7.3.11-arch1-2): automated checks 21/21 PASS, manual checks and audio diagnosis passed; reports under `docs/hardware/dell-latitude-5300/reports/`. Follow-ups carried forward: Hyprland touch/tap interaction (Phase 4), battery replacement re-check (D-64); Bluetooth pairing + `rfkill` toggling was closed in Phase 3 (`common/scripts/services-checks.sh`).

Device facts live in [hardware/dell-latitude-5300/README.md](../hardware/dell-latitude-5300/README.md) and [inventory.md](../hardware/dell-latitude-5300/inventory.md). This note is only the Phase 2 implementation approach.

## Files

| File | Role |
| --- | --- |
| [`hardware/dell-latitude-5300/dependencies/hardware.txt`](../../hardware/dell-latitude-5300/dependencies/hardware.txt) | Device package list (D-59, D-60, D-61, D-69) |
| [`hardware/dell-latitude-5300/scripts/hardware.sh`](../../hardware/dell-latitude-5300/scripts/hardware.sh) | Installs the device packages, applies the BAT0 charge threshold end = 80 (D-64), prints the remaining manual checks — idempotent, uses sudo |
| [`hardware/dell-latitude-5300/scripts/verify-hardware.sh`](../../hardware/dell-latitude-5300/scripts/verify-hardware.sh) | Automated Phase 2 acceptance checks: PASS/FAIL per criterion, lists the manual checks; non-destructive |
| [`hardware/dell-latitude-5300/scripts/inventory.sh`](../../hardware/dell-latitude-5300/scripts/inventory.sh) | Read-only collection of the current hardware facts (every row of `inventory.md`) |
| [`hardware/dell-latitude-5300/scripts/manual-checks.sh`](../../hardware/dell-latitude-5300/scripts/manual-checks.sh) | Interactive manual checks: runs the commands, asks for what only a person can observe, records PASS/FAIL/SKIP |
| [`hardware/dell-latitude-5300/scripts/audio-checks.sh`](../../hardware/dell-latitude-5300/scripts/audio-checks.sh) | Interactive audio diagnosis for HW-DELL5300-4 when the audio check fails: mixer state, sane mixer settings, `/dev/snd` holders, kernel messages, speaker test (with optional mixer reset), microphone peak measurement (silence is a FAIL) |
| [`docs/hardware/dell-latitude-5300/reports/`](../hardware/dell-latitude-5300/reports/README.md) | Dated reports written by the five scripts above when run from a checkout (committed as evidence) |
| [`install.sh`](../../install.sh) | Entry point — on the installed Dell it runs `hardware.sh` (Phase 2) |
| [`verify.sh`](../../verify.sh) | Entry point — runs Phase 1 checks, then the device overlay `verify-hardware.sh` on a Dell Latitude 5300 |

## Hardware summary (verified 2026-12-28, see inventory)

| Part | Detected | Driver / stack |
| --- | --- | --- |
| CPU | Intel Core i5-8265U (Whiskey Lake, 8 threads) | `intel-ucode` |
| GPU | Intel UHD Graphics 620 `8086:3ea0` | `i915`, Mesa, `vulkan-intel`, `intel-media-driver` (iHD) |
| Wi-Fi | Intel Wireless-AC 9560 `8086:9df0` | `iwlwifi` + `iwlwifi-9000-pu-b0-jf-b0-*` firmware |
| Bluetooth | Intel `8087:0aaa` (`btusb` + `btintel`), firmware `intel/ibt-17-16-1`, `hci0`, BT 5.1 | BlueZ (Phase 3); enabled in BIOS 2026-12-28 |
| Audio | Intel HDA `8086:9dc8` + Realtek ALC3254 | `snd_hda_intel` (kernel default, no SOF) |
| Touchscreen | `SAPS2101:00 1FD2:8001` (i2c HID) | `hid-multitouch` |
| Touchpad | `DELL08B7:00 044E:120A` (i2c HID) | `hid-multitouch`, tap-to-click (D-41), natural scrolling (D-65) |
| Battery | `BAT0`, end + start thresholds supported; health ≈ 57% (replacement on order) | threshold end = 80 only (D-64), service in Phase 9 |
| Suspend | `[s2idle] deep` | s2idle (D-63), `deep` as fallback |
| Display | LG 13.3" 1920x1080 @ 60 Hz (48 Hz alt) | `eDP-1` scale 1 (D-66) |
| External | `DP-1`, `HDMI-A-1`, `HDMI-A-2` | preferred, auto, right of `eDP-1`, scale 1 (D-67) |
| Backlight | `intel_backlight` (max 120000) | native, no `acpi_backlight` parameter |
| Fingerprint | none | HW-DELL5300-8 N/A (D-68) |

## Decisions (D-59…D-69)

| Decision | Choice |
| --- | --- |
| D-59 Firmware/microcode | `linux-firmware` (meta) + `intel-ucode` — `linux-firmware-intel` supplies the 9560 Wi-Fi and Intel Bluetooth firmware |
| D-60 Graphics | `mesa` + `vulkan-intel` + `intel-media-driver` (iHD, Gen9.5); no 32-bit libs |
| D-61 Audio | Kernel-default HDA (`snd_hda_intel` + ALC3254); no SOF forcing, no audio kernel parameters |
| D-62 Bluetooth | Enable Bluetooth in BIOS (Wireless Devices) and re-verify — **done 2026-12-28: adapter `hci0` enumerates, firmware `ibt-17-16-1` loads, `rfkill` clean** |
| D-63 Suspend | `s2idle` (kernel default, no `mem_sleep_default`); `deep` (S3) fallback if resume/drain problems |
| D-64 Charge threshold | `BAT0`: set `charge_control_end_threshold` = 80 only; leave `charge_control_start_threshold` at 50 |
| D-65 Touchpad | Natural scrolling on (tap-to-click already D-41) |
| D-66 Internal panel | `eDP-1` 1920x1080@60 Hz, scale 1 |
| D-67 External rule | All external connectors (`HDMI-A-1`, `DP-1`, `HDMI-A-2`): preferred, auto, right of `eDP-1`, scale 1 |
| D-68 Fingerprint | Not present — HW-DELL5300-8 N/A |
| D-69 Package location | Device packages live in `hardware/dell-latitude-5300/dependencies/` |

## Packages

`hardware/dell-latitude-5300/dependencies/hardware.txt`:

```
linux-firmware
intel-ucode
mesa
vulkan-intel
intel-media-driver
```

Notes:

- `linux-firmware` is the Arch default and may already be provided by the Phase 1 archinstall config; `pacman -S --needed` makes the list idempotent either way.
- Hardware brought up by `linux-firmware-intel` on this machine: `iwlwifi-9000-pu-b0-jf-b0-*` (Wi-Fi 9560) and `intel/ibt-17-16-1.sfi`/`.ddc` (Bluetooth).
- Verification tools (`libva-utils` for `vainfo`, `vulkan-tools` for `vulkaninfo`, `libinput-tools` for the input capture, `alsa-utils` for the Phase 2 audio checks before Phase 3) are optional one-off checks, not runtime dependencies — `manual-checks.sh` and `audio-checks.sh` offer to install them. `alsa-utils` becomes a runtime package in Phase 3 (`common/dependencies/system-services.txt`) because `alsa-restore.service` restores the ALC3254 mixer quirk at boot (D-87).
- No device kernel parameters and no device module options are planned (HDA default, s2idle default, native `intel_backlight`).

## Procedure (on the installed system)

1. Connect the network and get the repo onto the installed system (Phase 1 step 5 in [install.md](../install.md)).
2. Install the device packages and apply the charge threshold:

   ```bash
   bash hardware/dell-latitude-5300/scripts/hardware.sh   # or: bash install.sh
   ```

3. Collect the current facts and compare them with [inventory.md](../hardware/dell-latitude-5300/inventory.md):

   ```bash
   bash hardware/dell-latitude-5300/scripts/inventory.sh
   ```

4. Run the automated checks (Phase 1 + Phase 2 on the Dell):

   ```bash
   bash verify.sh
   ```

5. Each script also saves its output as a dated report in `docs/hardware/dell-latitude-5300/reports/` (`<date>-hardware.txt`, `<date>-inventory.md`, `<date>-verify-hardware.txt`, `<date>-manual-checks.txt`, `<date>-audio-checks.txt`). Commit those reports and pull them to the review machine for analysis; re-running on the same day overwrites that day's file. `NO_REPORT=1` skips writing, `REPORT_DIR=<dir>` redirects.

6. Run the interactive manual checks (GPU runtime, audio, suspend/resume, Fn keys, external monitor, touchscreen/touchpad, battery replacement):

   ```bash
   bash hardware/dell-latitude-5300/scripts/manual-checks.sh
   ```

7. If audio fails (speaker silent or microphone captures nothing), run the audio diagnosis — it inspects the mixer and codec, applies sane mixer settings, tests the speaker with an optional mixer reset and measures the microphone signal peak:

   ```bash
   bash hardware/dell-latitude-5300/scripts/audio-checks.sh
   ```

8. Update `inventory.md`, the device `README.md` and the roadmap statuses, then commit the reports.

## Phase 2 execution checklist (after Phase 1)

1. Re-run the inventory checks on the fresh install and confirm the recorded values (microcode revision, `iwlwifi`, codec, devices, battery, suspend modes, displays) — `bash hardware/dell-latitude-5300/scripts/inventory.sh`.
2. Graphics: `vainfo` shows iHD/VA-API entries for UHD 620; `vulkaninfo --summary` shows the Intel ANV device.
3. Wi-Fi: `iwctl`/`nmcli` associates; `rfkill block/unblock wifi` toggles cleanly.
4. Bluetooth: keep BIOS → Wireless Devices → Bluetooth enabled (required for the adapter to enumerate — done 2026-12-28); confirm `hci0` enumerates, `ibt-17-16-1` firmware loads and `rfkill block/unblock bluetooth` works; pairing/usage is verified in Phase 3 (BLUE-1).
5. Audio: speaker playback, headphone jack detection (plug/unplug), microphone recording — all via PipeWire in Phase 3.
6. Power/suspend: `systemctl suspend` on s2idle; wake via lid, keyboard, power button; check standby drain; if unsatisfactory, try `mem_sleep_default=deep` and record.
7. Charge threshold: write 80 to `charge_control_end_threshold` and confirm it holds until Phase 9 provides the service. A replacement battery is arriving — after fitting it, re-check health, the supply name and that both threshold files still exist.
8. Fn keys: capture volume, mic-mute and brightness key events with `wev` / `libinput debug-events` (package `libinput-tools`); confirm brightness moves `intel_backlight`; record key codes for Phase 4 keybinds.
9. Displays: confirm `eDP-1` at 1920x1080@60; plug an external monitor to verify the `HDMI-A-1` / `DP-1` names and right-of-`eDP-1` behaviour (full verification in Phase 4).
10. Update device `README.md` statuses from pending to verified and tick the Phase 2 roadmap items.

## Outcome

Phase 2 is done — verified on the fresh Arch install on 2026-12-28 (kernel 7.3.11-arch1-2). Reports: [`reports/`](../hardware/dell-latitude-5300/reports/README.md).

- **Automated (`verify-hardware.sh`):** 21 PASS, 0 FAIL — packages, microcode `0x100`, `i915`, `iwlwifi` + firmware, `hci0` + `ibt-17-16-1`, `snd_hda_intel` + ALC3254, touchscreen `1FD2:8001` and touchpad `044E:120A` (`hid-multitouch`), s2idle, `BAT0` threshold end = 80, `intel_backlight`, `eDP-1` 1920x1080, external connectors `DP-1`/`HDMI-A-1`/`HDMI-A-2`. Optional runtime: `vainfo` iHD, `vulkaninfo` Intel UHD 620 (WHL GT2).
- **Manual (`manual-checks.sh`):** headphone jack, suspend/resume on s2idle (wake via keyboard) and `deep` fallback, brightness control, external monitor hotplug on `HDMI-A-1`, all six Fn keys captured, touchscreen/touchpad input events.
- **Audio (`audio-checks.sh`):** kernel-default HDA + ALC3254 works with no module options — speakers, headphone jack and microphone verified (D-61 confirmed). The default mixer state left the speakers silent (`Master` 69 %, `Auto-Mute Mode` Enabled); setting `Master` 100 % and `Auto-Mute Mode` Disabled fixes it — PipeWire/WirePlumber manages the mixer from Phase 3.
- **Fn key codes** (for Phase 4 keybinds): `KEY_MUTE` 113, `KEY_VOLUMEDOWN` 114, `KEY_VOLUMEUP` 115 (event3 keyboard); `KEY_MICMUTE` 248 (event12 Dell WMI hotkeys); `KEY_BRIGHTNESSDOWN` 224, `KEY_BRIGHTNESSUP` 225 (event4 Video Bus).
- **Script fixes from the first run:** HID devices match by vendor/product ID from `HID_ID` (the sysfs name is `0018:1FD2:8001.0001`, not `i2c-SAPS2101:00`); firmware matches compressed `*.ucode.zst`; the `libinput` CLI is in `libinput-tools` (verification-only package, not a device dependency).
- **Follow-ups:** fit the replacement battery and re-check health, supply name and threshold files (D-64); touch/tap interaction in Hyprland in Phase 4. Bluetooth pairing and `rfkill` toggling were closed in Phase 3 (`services-checks.sh`, 13/13 PASS).

# Dell Latitude 5300 (touchscreen)

Device folder for the current laptop, **Hardware layer** on top of the common base.

Facts marked *unverified* are collected from the machine into [inventory.md](inventory.md) during roadmap Phases 1–2, then this page is updated.

## Identity

| Item | Value | Status |
| --- | --- | --- |
| Vendor / model | Dell Latitude 5300 (touchscreen) | given |
| Boot mode | UEFI, GPT (NVMe `nvme0n1`) | verified |
| CPU | Intel Core i5-8265U (Whiskey Lake, 8 threads) | verified |
| GPU | Intel UHD Graphics 620 (`i915`) | verified |
| Wi-Fi | Intel Wireless-AC 9560 (`iwlwifi`) | verified |
| Bluetooth | Intel `8087:0aaa` (`btusb` + `btintel`, firmware `ibt-17-16-1`, adapter `hci0`, BT 5.1) | verified |
| Audio | HDA controller `8086:9dc8` + Realtek ALC3254 (`snd_hda_intel`; no SOF) | verified |
| Touchscreen | present — `SAPS2101:00 1FD2:8001` (`hid-multitouch`) | verified |
| Touchpad | present — `DELL08B7:00 044E:120A` (`hid-multitouch`) | verified |
| Fingerprint reader | not present — N/A (D-68) | verified |
| Battery | `BAT0`; end + start charge thresholds supported | verified |
| Internal display | `eDP-1`, 13.3" LG, 1920x1080 @ 60 Hz (48 Hz alt), scale 1 | verified |
| Kernel / firmware | — | fresh install from scratch (D-01) |

## Device-specific requirements

| ID | Requirement | Status |
| --- | --- | --- |
| HW-DELL5300-1 | Intel CPU microcode and the integrated graphics stack (Mesa, Vulkan Intel, hardware video decode) installed and verified. | **verified** on the fresh install: microcode `0x100`, `i915`, VA-API iHD (vainfo), Vulkan Intel UHD 620 (vulkaninfo) |
| HW-DELL5300-2 | Wi-Fi and Bluetooth firmware/driver verified for the installed card; `rfkill` controls Wi-Fi/Bluetooth as expected. | **verified** on the fresh install: `iwlwifi` + `iwlwifi-9000-*.ucode.zst`, `hci0` + `ibt-17-16-1`, rfkill devices present; `rfkill` toggling + pairing pending Phase 3 (BLUE-1) |
| HW-DELL5300-3 | Touchscreen works in Hyprland (touch/tap, scrolling); touchpad works with tap-to-click (D-41). No on-screen keyboard (D-50). | **verified** in Hyprland (Phase 4, 2026-12-28): touchscreen tap/click, touchpad tap-to-click and natural scrolling pass in `hyprland-checks.sh`; devices + input events verified in Phase 2 (191 touch / 544 touchpad events in 15 s) |
| HW-DELL5300-4 | Audio: speakers, headphone jack and microphone work; any codec/SOF module option needed is recorded here. | **verified**: speakers, headphone jack and microphone work with kernel-default `snd_hda_intel` + ALC3254 (D-61), no module options; mixer must be sane (`Master` 100%, `Auto-Mute Mode` Disabled) — managed by PipeWire in Phase 3 |
| HW-DELL5300-5 | Power: `charge_control_end_threshold` checked for each battery; if present, the threshold is applied by the power service (POWER-3); suspend/resume verified, wake from lid/keyboard/power button works. | **verified**: threshold end = 80 (start left at the firmware default 50), now persisted by `battery-charge-threshold.service` at boot and after every resume (Phase 9, D-159; 100 → 80 re-apply verified); suspend/resume on s2idle (wake via keyboard) and `deep` fallback work, and Phase 9 locks before every suspend so wake lands on hyprlock (D-161); lid rule on this laptop: logind `HandleLidSwitch=ignore`, Hyprland `Lid Switch` bind → `lid.sh` (D-163); replacement battery pending |
| HW-DELL5300-6 | Keyboard/hardware keys: Fn volume, microphone mute and brightness keys mapped; brightness controllable via the backlight device. | **verified**: Fn keys captured — `KEY_MUTE`/`KEY_VOLUMEDOWN`/`KEY_VOLUMEUP` (event3), `KEY_MICMUTE` (event12 Dell WMI hotkeys), `KEY_BRIGHTNESSDOWN`/`UP` (event4 Video Bus); brightness moves `intel_backlight` |
| HW-DELL5300-7 | Displays: internal panel mode/scale recorded in the Hyprland monitor rule; external output(s) extend to the right by default (D-03); manual display-menu changes persist (D-43). | **verified**: `eDP-1` 1920x1080@60 scale 1 (D-66); `HDMI-A-1` hotplug works; rules `HDMI-A-1`/`DP-1`/`HDMI-A-2` (D-67) in Phase 4 |
| HW-DELL5300-8 | Optional/future: fingerprint reader (if present) for PAM login/lock/sudo — not part of v1. | not present — N/A (D-68) |

## Known points of attention

- **Charge threshold** — supported on `BAT0` (both `charge_control_end_threshold` and `charge_control_start_threshold`): set end = 80 only, leave start at the firmware default 50 (D-64). Re-applied by `battery-charge-threshold.service` at boot and after every resume (Phase 9, D-159).
- **Battery** — original cell reports roughly 57% of design capacity (1424 vs 2500 mAh at check); a **replacement battery is on order (arriving in a few days)** — re-check health, supply name and threshold files after fitting it (D-64).
- **Wi-Fi card** — Intel Wireless-AC 9560 (`iwlwifi`, firmware from `linux-firmware-intel`); verified working, `rfkill` clean (`dell-wifi`, `phy0`).
- **Bluetooth** — Intel Bluetooth on the same CNVi module (`8087:0aaa`, `btusb` + `btintel`, firmware `intel/ibt-17-16-1` from `linux-firmware-intel`); verified working after **enabling Bluetooth in the BIOS** (it did not enumerate with the BIOS setting off). Note for reinstall: ensure BIOS → Wireless Devices → Bluetooth stays enabled (D-62).
- **Touch** — touchscreen `SAPS2101` and touchpad `DELL08B7` both on `hid-multitouch`; no on-screen keyboard (D-50), touchscreen gestures out of scope (SESSION-4); natural scrolling on (D-65).
- **Intel iGPU** — UHD 620 (`i915`); blur/animations (D-14) should stay within iGPU capability; tune effects in the device config if needed.
- **Audio** — kernel-default HDA (`snd_hda_intel` + Realtek ALC3254); verified working for speakers, headphone jack and microphone with no module options (D-61). The mixer must be sane: `Master` at 100 % and `Auto-Mute Mode` Disabled (the initial default left the speakers silent). PipeWire/WirePlumber takes over mixer management in Phase 3; the device overlay script `hardware/dell-latitude-5300/scripts/audio-mixer.sh` applies and persists the quirk (`alsactl store`, D-87) and `bash hardware/dell-latitude-5300/scripts/audio-checks.sh` diagnoses it.
- **Suspend** — `s2idle` verified (suspend/resume, wake via keyboard); `deep` (S3) also resumes and stays the fallback (D-63). Phase 9 adds lock-before-sleep (`hypridle` `before_sleep_cmd`/`inhibit_sleep = 3`), the lid rule (`lid.sh`, logind `HandleLidSwitch=ignore`) and `HandlePowerKey=suspend` (D-161, D-163); wake lands on hyprlock. Standby drain is checked in Phase 9.
- **Displays** — internal `eDP-1` 1920x1080@60 Hz, scale 1 (D-66); external `DP-1`, `HDMI-A-1`, `HDMI-A-2` all extend right, scale 1 (D-67); `HDMI-A-1` hotplug verified.

## Device files

| Path | Contents |
| --- | --- |
| [inventory.md](inventory.md) | Verified hardware facts and the checks that produced them |
| [`hardware/dell-latitude-5300/dependencies/`](../../../hardware/dell-latitude-5300/dependencies/hardware.txt) | Package lists only this device needs — `hardware.txt` (D-59, D-60, D-61, D-69) |
| [`hardware/dell-latitude-5300/scripts/hardware.sh`](../../../hardware/dell-latitude-5300/scripts/hardware.sh) | Phase 2 setup: installs the device packages, applies the charge threshold end = 80 (D-64) |
| [`hardware/dell-latitude-5300/scripts/inventory.sh`](../../../hardware/dell-latitude-5300/scripts/inventory.sh) | Read-only collection of the current hardware facts |
| [`hardware/dell-latitude-5300/scripts/verify-hardware.sh`](../../../hardware/dell-latitude-5300/scripts/verify-hardware.sh) | Automated Phase 2 acceptance checks (run by `verify.sh`) |
| [`hardware/dell-latitude-5300/scripts/manual-checks.sh`](../../../hardware/dell-latitude-5300/scripts/manual-checks.sh) | Interactive guide for the manual Phase 2 checks (GPU runtime, audio, suspend, Fn keys, monitor, touch, battery) |
| [`hardware/dell-latitude-5300/scripts/audio-checks.sh`](../../../hardware/dell-latitude-5300/scripts/audio-checks.sh) | Interactive audio diagnosis (HW-DELL5300-4): mixer state, sane mixer settings, `/dev/snd` holders, speaker test with mixer reset, microphone signal peak |
| [`hardware/dell-latitude-5300/scripts/audio-mixer.sh`](../../../hardware/dell-latitude-5300/scripts/audio-mixer.sh) | Phase 3 device overlay: applies and persists the ALC3254 mixer quirk (Master 100 %, Auto-Mute Mode Disabled; `alsactl store`, D-87) |
| [reports/](reports/README.md) | Dated output reports from the device scripts (committed as verification evidence) |
| `hardware/dell-latitude-5300/config/` | Stow packages with device-specific config/overrides (planned — e.g. monitor rules D-66/D-67 or reduced effects if the iGPU needs it) |

Status: **Phase 2 verified on the fresh Arch install (2026-12-28)** — automated checks PASS (24 with the Phase 3 Auto-Mute check), manual checks and audio diagnosis passed (reports under [`reports/`](reports/README.md)). Phase 2 follow-ups: fit the replacement battery and re-check health/supply name/threshold files (D-64). Bluetooth pairing and `rfkill` toggling were closed in Phase 3 (`common/scripts/services-checks.sh`, 13/13 PASS); Hyprland touch/tap interaction and display hotplug were closed in Phase 4 (`common/scripts/hyprland-checks.sh`).

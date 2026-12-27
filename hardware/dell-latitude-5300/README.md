# Dell Latitude 5300 (touchscreen)

Device folder for the current laptop, **Hardware layer** on top of the hardware-agnostic base.

Facts marked *unverified* are collected from the machine into [inventory.md](inventory.md) during roadmap Phases 1–2, then this page is updated.

## Identity

| Item | Value | Status |
| --- | --- | --- |
| Vendor / model | Dell Latitude 5300 (touchscreen) | given |
| Boot mode | UEFI, GPT | unverified |
| CPU | Intel (8th-gen class; exact model to confirm) | unverified |
| GPU | Intel integrated only (to confirm) | unverified |
| Wi-Fi / Bluetooth | to identify — card is configuration-dependent | unverified |
| Audio | controller/codec (HDA or Intel SOF) to confirm | unverified |
| Touchscreen | present | given |
| Touchpad | present | unverified |
| Fingerprint reader | present or not — to check | unverified |
| Battery | supply name (`BAT0`/`BAT1`), charge threshold support | unverified |
| Internal display | resolution / refresh | unverified |
| Kernel / firmware | — | fresh install from scratch (D-01) |

## Device-specific requirements

| ID | Requirement |
| --- | --- |
| HW-DELL5300-1 | Intel CPU microcode and the integrated graphics stack (Mesa, Vulkan Intel, hardware video decode) installed and verified. |
| HW-DELL5300-2 | Wi-Fi and Bluetooth firmware/driver verified for the installed card; `rfkill` controls Wi-Fi/Bluetooth as expected. |
| HW-DELL5300-3 | Touchscreen works in Hyprland (touch/tap, scrolling); touchpad works with tap-to-click (D-41). On-screen keyboard for touch-only login/lock if O-10 decides to include one. |
| HW-DELL5300-4 | Audio: speakers, headphone jack and microphone work; any codec/SOF module option needed is recorded here. |
| HW-DELL5300-5 | Power: `charge_control_end_threshold` checked for each battery; if present, the threshold is applied by the power service (POWER-3); suspend/resume verified, wake from lid/keyboard/power button works. |
| HW-DELL5300-6 | Keyboard/hardware keys: Fn volume, microphone mute and brightness keys mapped; brightness controllable via the backlight device. |
| HW-DELL5300-7 | Displays: internal panel mode/scale recorded in the Hyprland monitor rule; external output(s) extend to the right by default (D-03). |
| HW-DELL5300-8 | Optional/future: fingerprint reader (if present) for PAM login/lock/sudo — not part of v1. |

## Known points of attention

- **Charge threshold** varies across Dell models — treat as optional and verify on the machine (POWER-3).
- **Wi-Fi card** depends on the order configuration — identify before adding firmware.
- **Touch** — touch-only login/lock needs an on-screen keyboard decision (O-10); touchscreen gestures are out of scope (SESSION-4).
- **Intel iGPU** — blur/animations (D-14) should stay within iGPU capability; tune effects in the device config if needed.
- **Audio** — if speakers/headphones/mic are not detected, check whether an Intel DSP/SOF driver option is needed and record it here.
- **Suspend** — verify which sleep mode the firmware uses (s2idle/S3) and that wake works; record in `inventory.md`.

## Device overlay contents

| Path | Contents |
| --- | --- |
| [inventory.md](inventory.md) | Verified hardware facts and the checks that produced them |
| [dependencies/](dependencies/README.md) | Package lists only this device needs (planned) |
| [scripts/](scripts/README.md) | Setup scripts only this device needs (planned) |
| [config/](config/README.md) | Stow packages with device-specific config/overrides (planned) |

Status: facts unverified; no device-specific dependencies, scripts or configs yet.

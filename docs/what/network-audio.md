# Network, Bluetooth and audio services

**Status:** decided (D-08)
**Applies to:** hardware-agnostic core (Wi-Fi/BT hardware and audio codec quirks are device-specific)

## Purpose

The system services behind the shell's Wi-Fi, Bluetooth and audio menus ([quickshell.md](quickshell.md)) and behind key binds and OSD.

## Network

| ID | Requirement |
| --- | --- |
| NET-1 | **NetworkManager** manages all networking: Wi-Fi and wired Ethernet (wired auto-connects via DHCP); Wi-Fi profiles are stored by NetworkManager. |
| NET-2 | The only Wi-Fi UI is the shell's Wi-Fi menu; no tray applets (nm-applet) are used. Wi-Fi password prompts are handled inside the shell through NetworkManager's secret agent. |
| NET-3 | Wi-Fi secrets are never stored in this repo; credentials are entered interactively and kept by NetworkManager. |

## Bluetooth

| ID | Requirement |
| --- | --- |
| BLUE-1 | **BlueZ** provides Bluetooth (`bluetooth.service` enabled); the shell's Bluetooth menu is the only Bluetooth UI (no blueman). |
| BLUE-2 | Pairing, connecting/disconnecting and adapter on/off are done from the menu (BT-1…BT-4). |
| BLUE-3 | Bluetooth hardware and firmware needs are documented per device. |

## Audio

| ID | Requirement |
| --- | --- |
| AUD-1 | **PipeWire** with **WirePlumber** is the only audio server; PulseAudio is not installed; ALSA clients pass through PipeWire. |
| AUD-2 | Output/input device selection, volume and mute are exposed in the audio menu (AUDIO-1…AUDIO-4) and by the media keys with OSD (OSD-1). |
| AUD-3 | Hotplug events (headphones, HDMI/DP monitors) update devices, the audio menu and the bar icon without restarting the shell. |

## Acceptance

- Connect, use and disconnect Wi-Fi through the shell (and wired Ethernet automatically when plugged in).
- `systemctl status NetworkManager bluetooth` healthy; `pipewire` and `wireplumber` user services active.
- Play audio from two apps simultaneously; switch output devices from the menu; mic records.
- Pair, use and disconnect a Bluetooth device (e.g. headphones) from the menu.
- On headphone plug/unplug the audio menu and bar icon update within a moment.

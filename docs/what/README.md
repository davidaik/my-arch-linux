# WHAT — what this setup will be

Single source of truth for **what** the Arch + Hyprland + Quickshell setup contains and how it must behave. This directory is common to every machine: anything that depends on a specific machine lives in `docs/hardware/<device>/` and `hardware/<device>/`.

## Status vocabulary

- **Decided** — agreed in the requirements Q&A; recorded in [decisions.md](decisions.md).
- **Proposed** — written into the WHAT docs as a sensible default; confirm or amend.
- **Open** — not decided yet; tracked with candidates in [decisions.md](decisions.md).

Every requirement has a stable ID (`BAR-2`, `POWER-3`, …). Roadmap phases and later acceptance checks refer to these IDs.

## System at a glance

```mermaid
flowchart LR
    BOOT["UEFI → bootloader → Arch"] --> GREETD[greetd]
    GREETD --> GREETER["Quickshell greeter"]
    GREETER -->|"PAM login"| HYPR[Hyprland]
    HYPR --> SHELL["Quickshell shell"]
    SHELL --> BAR["Top bar"]
    SHELL --> LAUNCH["App launcher"]
    SHELL --> DOCK["Dock"]
    SHELL --> NOTIF["Notifications + OSD"]
    BAR --> CC["Control center"]
    BAR --> MENUS["Wi-Fi · Bluetooth · Display · Audio menus"]
    HYPR --> IDLE["hypridle → hyprlock → suspend"]
    HYPR --> SVC["NetworkManager · BlueZ · PipeWire · PPD · polkit · gnome-keyring · udisks2"]
```

## Documents

| Doc | What it defines |
| --- | --- |
| [overview.md](overview.md) | Goals, principles, architecture, glossary |
| [base-system.md](base-system.md) | Base Arch install — partitioning, filesystem, encryption, swap, kernel, bootloader (options open) |
| [desktop-session.md](desktop-session.md) | Hyprland session — startup, inputs, monitors, session services, screenshots, clipboard |
| [login.md](login.md) | greetd + Quickshell greeter |
| [quickshell.md](quickshell.md) | Shell UIs — top bar, control center, Wi-Fi/Bluetooth/display/audio menus, app launcher, dock, notifications, OSD |
| [settings.md](settings.md) | Where every setting is saved, how it is applied and recovered |
| [power.md](power.md) | Power profiles and battery charge threshold |
| [lock-idle.md](lock-idle.md) | hypridle idle timeline, hyprlock lock screen, suspend, lid behaviour |
| [network-audio.md](network-audio.md) | NetworkManager, BlueZ, PipeWire/WirePlumber services |
| [keybinds.md](keybinds.md) | Keyboard shortcut scheme |
| [apps.md](apps.md) | Default applications |
| [files.md](files.md) | Files — Quickshell-native file manager: plan, requirements (FILES-…) and the open feature Q&A (replaces Dolphin, D-247) |
| [design-system.md](design-system.md) | Design system — shared visual tokens and rules for every UI surface |
| [deployment.md](deployment.md) | Repo conventions — stow packages, scripts, dependency lists |
| [decisions.md](decisions.md) | Decision register — decided / proposed / open |

Hardware-specific: [docs/hardware/README.md](../hardware/README.md) · [Dell Latitude 5300](../hardware/dell-latitude-5300/README.md)

Reference material (inspiration only, never an implicit decision — D-16): [docs/reference/](../reference/README.md)

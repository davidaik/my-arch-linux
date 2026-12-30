# Overview

**Status:** foundation decided
**Applies to:** common core

## Goals

- A single-user laptop running Arch Linux with Hyprland on Wayland.
- Every shell surface — top bar, control center, menus, launcher, dock, notifications, OSD and the login greeter — built with Quickshell, in one consistent visual style.
- A laptop that is pleasant day to day: graphical login, working power management and battery care, automatic external-display handling, keyboard-first operation.
- Fully documented: **WHAT** (this directory) then **HOW** ([roadmap.md](../roadmap.md), scripts, configs, dependency lists), reproducible from a fresh Arch install.
- Structured so a second machine is added by writing one device folder pair (`docs/hardware/<device>/` + `hardware/<device>/`), without touching the common core.

## Non-goals (v1)

- Multi-user setups, remote login, multi-seat.
- Dual boot.
- Features not listed in the WHAT docs; anything optional is marked *nice-to-have* or captured under open decisions.

## Principles

1. **Quickshell is the shell.** Bar, control center, Wi-Fi/Bluetooth/display/audio menus, launcher, dock, notifications, OSD, the lock screen and the login greeter are Quickshell UIs. The only non-Quickshell desktop UIs are Hyprland itself and hypridle (idle daemon); hyprlock remains as the lock-screen fallback when the shell is not running (D-180).
2. **The shell is a front-end.** Network, Bluetooth, audio, power profiles, brightness and display state are owned by system services (NetworkManager, BlueZ, PipeWire/WirePlumber, power-profiles-daemon, sysfs, Hyprland). The shell reads and changes that state; it never keeps a parallel copy.
3. **Two layers.** Common core in `docs/what/` and `common/`; device overlays in `docs/hardware/<device>/` and `hardware/<device>/`. No machine names in the common parts.
4. **Docs first, then scripts.** Implementation details and exact commands are decided when a roadmap phase starts and recorded next to the scripts.
5. **The repo is the source of truth.** Configs and scripts live here and are stowed/run; no hand edits on the machine outside the repo.
6. **One design system.** Every visual surface follows [design-system.md](design-system.md); components consume shared tokens, never ad-hoc values.
7. **Reference ≠ decision.** External projects and dotfiles are kept in `docs/reference/` for inspiration only; nothing is adopted from them unless it is explicitly decided and recorded in [decisions.md](decisions.md).

## Architecture

```mermaid
flowchart TB
    UEFI["UEFI firmware"] --> BL["systemd-boot<br/>(ext4 root, no encryption)"]
    BL --> KERNEL["Linux kernel + initramfs"]
    KERNEL --> GREETD[greetd]
    GREETD --> GREETER["Quickshell greeter"]
    GREETER -->|"PAM login"| HYPR["Hyprland session"]
    HYPR --> SHELL["Quickshell shell"]
    SHELL --> BAR["Top bar"]
    BAR --> CC["Control center"]
    BAR --> MENUS["Wi-Fi · Bluetooth · Display · Audio menus"]
    BAR --> BELL["Notification history"]
    SHELL --> LAUNCH["App launcher"]
    SHELL --> DOCK["Dock"]
    SHELL --> NOTIF["Notification daemon + popups"]
    SHELL --> OSD["OSD popups"]
    SHELL --> LOCKUI["Lock screen (WlSessionLock)"]
    HYPR --> IDLE["hypridle"] --> LOCK["lock.sh → shell lock (hyprlock fallback)"] --> SUSPEND["suspend"]
    HYPR --> SVC["NetworkManager · BlueZ · PipeWire/WirePlumber · power-profiles-daemon · polkit agent · portals · gnome-keyring · udisks2"]
```

## Boot-to-desktop story

1. UEFI boots systemd-boot, which loads the `linux` kernel and initramfs from the ext4 root (no encryption, D-29…D-33).
2. systemd starts; greetd launches the Quickshell greeter on the display(s).
3. The user authenticates with their password (PAM); Hyprland starts as the session.
4. Hyprland starts the Quickshell shell (bar, launcher, dock, notifications, OSD) and the session services (hypridle, polkit agent, portals, gnome-keyring unlocked at login, removable-media automount).
5. The user works: windows tile by Hyprland; the bar opens the control center, menus and notification history; keybinds open the launcher and terminal.
6. After the idle timeouts, hypridle locks the session (the in-shell Quickshell lock screen, D-180), then suspends.
7. Logging out ends Hyprland and returns to the greeter.

## Glossary

| Term | Meaning |
| --- | --- |
| Hyprland | Dynamic tiling Wayland compositor (window manager) |
| Quickshell | Qt/QML-based desktop shell toolkit used for all custom UIs |
| QML | Qt's declarative UI language |
| greetd | Minimal login manager daemon; starts the greeter, then the session |
| greeter | The login UI (here: built with Quickshell) |
| PAM | Pluggable Authentication Modules — auth stack used by login, lock and sudo |
| hypridle | Idle daemon — runs commands after idle timeouts |
| hyprlock | Screen locker — fallback lock screen when the shell is not running (the default lock is the in-shell Quickshell lock, D-180) |
| GNU stow | Symlinks config packages from this repo into `$HOME` |
| NetworkManager | Network connection manager (Wi-Fi, Ethernet) |
| BlueZ | Linux Bluetooth stack |
| PipeWire / WirePlumber | Audio/video server and its session manager |
| PPD | power-profiles-daemon — power-saver / balanced / performance |
| polkit | Privilege-prompt framework for desktop apps |
| portal | XDG desktop portals — file pickers, screenshots, etc. for apps |
| OSD | On-screen display popup (volume / brightness feedback) |
| stow package | Directory mirroring `$HOME` paths, linked in by stow |
| Design token | Named design value (colour, radius, font size, duration, shadow) consumed by all UI components |
| Material You / M3 | Material 3 colour-role system; palette generated from the wallpaper |
| Wallpaper-derived palette | Colour scheme (dark + light) generated from the current wallpaper image |
| Overview | Full-screen task switcher showing workspaces and window thumbnails |
| MPRIS | Standard D-Bus interface for media players (song info, play/pause/next) |
| Secret Service | D-Bus API for storing application secrets; gnome-keyring implements it (Chrome/libsecret) |
| Idle inhibitor | An application request that prevents idle actions (screen blank, lock, suspend), e.g. during video playback |
| OCR | Optical character recognition — extracting text from a screen region |
| Cheatsheet | In-shell overlay listing the current keybindings |
| Reference-only rule | External projects may inspire, but only explicit recorded decisions change our design or behaviour |

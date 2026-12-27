# Decision register

Every material decision about the WHAT.

- **Decided** — confirmed by the user (requirements Q&A).
- **Proposed** — written into the WHAT docs as a sensible default; confirm or amend. Changing one means editing the WHAT doc that references it.
- **Open** — no choice yet; lists candidates and the roadmap phase that needs it decided.

## Decided

| ID | Topic | Decision |
| --- | --- | --- |
| D-01 | Base OS | Arch Linux, fresh install from the official ISO; single OS (no dual boot); UEFI/GPT |
| D-02 | Device scope | Dell Latitude 5300 (touchscreen) first; one folder per future device under `hardware/` |
| D-03 | Displays | Laptop display + occasional external monitor; external extends to the right of the laptop by default |
| D-04 | Login UI | greetd + graphical Quickshell greeter |
| D-05 | Power profiles | power-profiles-daemon; battery charge threshold via `/sys/class/power_supply/*/charge_control_end_threshold` where supported |
| D-06 | Idle & lock | hypridle → hyprlock → suspend |
| D-07 | Shell UIs | Quickshell for top bar, control center, Wi-Fi/Bluetooth/display/audio menus, app launcher, dock, notification daemon + history, OSD popups, greeter |
| D-08 | Network, Bluetooth, audio | NetworkManager, BlueZ, PipeWire + WirePlumber |
| D-09 | App launcher | Quickshell-built |
| D-10 | Dock | Bottom, auto-hide |
| D-11 | Core apps | Terminal `foot`, editor `nano`, login shell `bash` |
| D-12 | Keyboard layout | `us` |
| D-13 | Deployment | GNU stow configs from `config/` into `$HOME`; per-component scripts; dependency lists |
| D-14 | Visual style | Dark, rounded, blurred/floating — modern Hyprland look |
| D-15 | Process | WHAT first (this spec); HOW decided per roadmap phase; hardware-agnostic core + hardware-specific folders |

## Proposed — confirm or amend

| ID | Topic | Proposal | Where |
| --- | --- | --- | --- |
| P-01 | Bar placement | One bar per active monitor; workspace strip per output; popups open on the monitor whose bar was clicked | [quickshell.md](quickshell.md) |
| P-02 | Dock display | Dock on the primary display only | [quickshell.md](quickshell.md) |
| P-03 | Session actions | Lock, logout, suspend, reboot, shutdown in the control center; confirmation for logout/reboot/shutdown | [quickshell.md](quickshell.md) |
| P-04 | Idle timings | Screen off 2 min, lock 5 min, suspend 15 min | [lock-idle.md](lock-idle.md) |
| P-05 | Charge threshold | 80% when supported | [power.md](power.md) |
| P-06 | Screenshots | Print = region, Super+Print = full screen, Super+Shift+Print = active window; save to `~/Pictures/Screenshots/` + clipboard | [keybinds.md](keybinds.md) |
| P-07 | Display changes | Manual display changes last for the session; default auto-extend is re-applied at boot/hotplug | [quickshell.md](quickshell.md) |
| P-08 | Lid close | Suspend only without an external display; with one, stay awake on it | [lock-idle.md](lock-idle.md) |
| P-09 | Keybind scheme | Super-based bindings in keybinds.md | [keybinds.md](keybinds.md) |
| P-10 | Locale & time | Locale `en_US.UTF-8`; `systemd-timesyncd` | [base-system.md](base-system.md) |
| P-11 | Do Not Disturb | No popups while DND is on; notifications still recorded in history | [quickshell.md](quickshell.md) |
| P-12 | Touchpad | Tap-to-click enabled | [desktop-session.md](desktop-session.md) |
| P-13 | Greeter power actions | Suspend, restart, shutdown on the greeter | [login.md](login.md) |

## Open

| ID | Decision | Candidates | Needed by | Notes |
| --- | --- | --- | --- | --- |
| O-01 | Bootloader | systemd-boot / GRUB | Phase 1 | Single-OS UEFI; systemd-boot is the natural candidate |
| O-02 | Root filesystem | ext4 / btrfs (+ snapshots) | Phase 1 | |
| O-03 | Encryption | LUKS2 full disk / none | Phase 1 | With LUKS the passphrase is asked before greetd (LOGIN-10) |
| O-04 | Swap & hibernation | zram / swapfile / swap partition; hibernate in scope? | Phase 1 | Hibernate also needs kernel/initramfs support |
| O-05 | Kernel | linux / linux-lts | Phase 1 | |
| O-06 | Web browser | firefox / chromium / other | apps phase | |
| O-07 | File manager | TBD — deferred by user | later | |
| O-08 | Clipboard manager | e.g. cliphist / none | Phase 4 | SESSION-8 |
| O-09 | Screenshot tool | e.g. grim + slurp + satty / hyprshot | Phase 4 | SESSION-7 |
| O-10 | On-screen keyboard | include for touch greeter/lock vs skip | Phase 5 | Touchscreen device (HW-DELL5300-3) |
| O-11 | Machine identity | username, hostname, timezone | Phase 1 | Placeholders `<user>`, `<host>`, `<timezone>` |

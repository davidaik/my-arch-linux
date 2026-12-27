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
| D-14 | Visual style | Dark, rounded, blurred/floating — modern Hyprland look; detailed by the design system ([design-system.md](design-system.md)) |
| D-15 | Process | WHAT first (this spec); HOW decided per roadmap phase; hardware-agnostic core + hardware-specific folders |
| D-16 | Reference rule | dots-hyprland (and any external project) is reference only — never an implicit decision; every adopted item is explicitly decided and recorded here |
| D-17 | Design derivation | Visual design derived from dots-hyprland: design language + exact reference values (blur, radii, timings, curves) adopted; our QML/config is written from scratch, no code copied (GPL-3.0 respected) |
| D-18 | Palette source | Wallpaper-derived Material You palette; dark default; both dark and light themes generated; light/dark toggle in control center + keybind |
| D-19 | Token model | Material 3 role set + layered surface aliases (layer 0/1/2 with on/hover/active/border) |
| D-20 | Bar shape | Floating pill bar with gaps is the default; solid full-width bar is a selectable option in the in-shell settings UI |
| D-21 | Control center | Stays an anchored panel under its bar button (current CC-1) — not a dots-style sidebar |
| D-22 | Transparency & blur | Blurred translucent surfaces like dots; opacity adapts to wallpaper vibrancy (auto transparency) |
| D-23 | Rounding | dots proportions: scale small 12 / normal 17 / large 23 / veryLarge 30, window rounding 18, Hyprland rounding 18 with squircle power 2.5 |
| D-24 | Typography | Rubik (main/UI), Space Grotesk (title/expressive), JetBrains Mono NF (monospace + numbers), Material Symbols Rounded (icons) |
| D-25 | Motion | Expressive motion like dots: bezier spatial/emphasized curves, 200–650 ms durations |
| D-26 | Added shell features | Overview/task switcher, wallpaper selector + theme switcher, clipboard history UI, media controls widget, keybind cheatsheet, screen OCR/translation, screen recording UI, in-shell settings UI |
| D-27 | Design system delivery | Spec document now ([design-system.md](design-system.md)); QML token module implemented in later phases |
| D-28 | Clipboard history | Recorded and browsable through a Quickshell UI; storage backend decided in HOW (cliphist candidate) — resolves O-08 |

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
| P-14 | Type scale & sizes | Reference baselines from dots-hyprland: font sizes 10/12/13/15/16/17/19/22 px (weights 450/550); bar height 40 px; gaps 4/5 px; popup 410, OSD 180, media controls 440×160, search 360, wallpaper selector 1200×690; shadow range 20, offset (0,2) | [design-system.md](design-system.md) |
| P-15 | Motion tokens | Reference curves/durations: expressiveFastSpatial 350 ms, expressiveDefaultSpatial 500 ms, expressiveSlowSpatial 650 ms, expressiveEffects 200 ms; element enter 400 ms, exit 200 ms, resize 300 ms, click bounce 400 ms, menu 350 ms; Hyprland leaf mapping (windows popin 80 %, layers popin 93 %) | [design-system.md](design-system.md) |
| P-16 | Active window border | Palette accent (primary) at reduced alpha instead of the reference's fixed teal `rgba(0DB7D455)`; inactive border transparent | [design-system.md](design-system.md) |
| P-17 | New keybindings | Overview Super+Tab; clipboard history Super+V; keybind cheatsheet Super+/; settings UI Super+Comma; wallpaper selector Super+Shift+W; light/dark toggle Ctrl+Super+Shift+D; OCR Super+Shift+X; screen recording Super+Shift+R | [keybinds.md](keybinds.md) |
| P-18 | State mixes | Hover `mix(layer, onLayer, 0.90)`, active `mix(layer, onLayer, 0.80)`, layer border `mix(outlineVariant, layer, 0.40)`, content opacity 0.90, auto-transparency formula | [design-system.md](design-system.md) |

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
| O-09 | Screenshot tool | e.g. grim + slurp + satty / hyprshot | Phase 4 | SESSION-7 |
| O-10 | On-screen keyboard | include for touch greeter/lock vs skip | Phase 5 | Touchscreen device (HW-DELL5300-3) |
| O-11 | Machine identity | username, hostname, timezone | Phase 1 | Placeholders `<user>`, `<host>`, `<timezone>` |
| O-12 | Media controls placement | bar module / control center card / both | Phase 6 | MEDIA-4 |

Resolved: **O-08 → D-28** (clipboard history UI in the shell; storage backend in HOW).

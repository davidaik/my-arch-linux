# Decision register

Every material decision about the WHAT.

- **Decided** — confirmed by the user (requirements Q&A).
- **Proposed** — written into the WHAT docs as a sensible default; confirm or amend. Changing one means editing the WHAT doc that references it.
- **Open** — no choice yet; lists candidates and the roadmap phase that needs it decided.

## Decided

| ID | Topic | Decision |
| --- | --- | --- |
| D-01 | Base OS | Arch Linux, fresh install from the official ISO; single OS (no dual boot); UEFI/GPT |
| D-02 | Device scope | Dell Latitude 5300 (touchscreen) first; one folder per future device under `docs/hardware/` and `hardware/` |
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
| D-15 | Process | WHAT first (this spec); HOW decided per roadmap phase; common core + hardware-specific folders; payload at the repo root (`common/`, `hardware/`), project docs in `docs/` |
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
| D-29 | Bootloader | systemd-boot — resolves O-01 |
| D-30 | Root filesystem | ext4 — resolves O-02 |
| D-31 | Encryption | No disk encryption (no LUKS) — resolves O-03 |
| D-32 | Swap | zram only; hibernation out of scope — resolves O-04 |
| D-33 | Kernel | `linux` — resolves O-05 |
| D-34 | Machine identity | Username, hostname and timezone are chosen interactively during the Arch install — not fixed in the repo (hostname defaults to `arch`, timezone defaults to `UTC`, D-55) — resolves O-11 |
| D-35 | Media controls placement | Both: bar module + control center card — resolves O-12 |
| D-36 | Active window border | Palette accent (primary) at reduced alpha; inactive border transparent (confirms P-16) |
| D-37 | New keybinds confirmed | Overview Super+Tab; clipboard history Super+V; cheatsheet Super+/; settings UI Super+Comma; wallpaper selector Super+Shift+W; dark/light Ctrl+Super+Shift+D; OCR Super+Shift+X; screen recording Super+Shift+R (confirms P-17) |
| D-38 | Web browser | Google Chrome — resolves O-06 |
| D-39 | Default wallpapers | A small curated default wallpaper set bundled in the repo (common assets) |
| D-40 | Reading font | Rubik (same family as main UI) |
| D-41 | Confirmed defaults | Bar placement (P-01), dock on primary display (P-02), session actions with confirmation (P-03), idle timings (P-04), 80% charge threshold (P-05), lid-close rule (P-08), DND behaviour (P-11), tap-to-click (P-12), greeter power actions (P-13) |
| D-42 | Screenshots | Region: Print and Super+Shift+S; full screen: Super+Print; active window: Super+Shift+Print; each saves to `~/Pictures/Screenshots/` and copies to the clipboard — resolves P-06 |
| D-43 | Display changes persist | Manual display changes in the display menu are saved and persist across reboots — resolves P-07 (amended from session-only) |
| D-44 | Keybind scheme | Super-based bindings as listed in [keybinds.md](keybinds.md) — resolves P-09 |
| D-45 | Locale & time | Locale `en_US.UTF-8`; clock synchronized with `systemd-timesyncd` — resolves P-10 |
| D-46 | Type scale & sizes | Reference baselines confirmed: font sizes 10/12/13/15/16/17/19/22 px (weights 450/550); bar height 40 px; gaps 4/5 px; popup 410, OSD 180, media controls 440×160, search 360, wallpaper selector 1200×690; shadow range 20, offset (0,2) — resolves P-14 |
| D-47 | Motion tokens | Reference curves/durations confirmed: expressiveFastSpatial 350 ms, expressiveDefaultSpatial 500 ms, expressiveSlowSpatial 650 ms, expressiveEffects 200 ms; element enter 400 ms, exit 200 ms, resize 300 ms, click bounce 400 ms, menu 350 ms; Hyprland leaf mapping (windows popin 80 %, layers popin 93 %) — resolves P-15 |
| D-48 | State mixes | Reference baselines confirmed: hover `mix(layer, onLayer, 0.90)`, active `mix(layer, onLayer, 0.80)`, layer border `mix(outlineVariant, layer, 0.40)`, content opacity 0.90, auto-transparency formula — resolves P-18 |
| D-49 | File manager | Dolphin — resolves O-07 (amended from Nautilus) |
| D-50 | On-screen keyboard | Skipped: no on-screen keyboard; touchscreen login/lock works without one — resolves O-10 |
| D-51 | Screenshot capture tool | `grim` + `slurp` — resolves O-09 |
| D-52 | Screenshot annotation | No automatic annotation step — screenshots save directly; `satty` is available as an optional manual annotation tool |
| D-53 | Screenshot feedback | A notification confirms each save with the file path (and clipboard copy) |
| D-54 | Base install method | Phase 1 base install is done with **archinstall** driven by a config JSON committed in the repo (`common/archinstall/config.json`); username/hostname/timezone are prompted/overridden at install (D-34) — Phase 1 HOW decision |
| D-55 | Phase 1 install flow | A wrapper script (`common/scripts/base.sh`) prompts only disk, username, password, hostname (default `arch`) and timezone (default `UTC`), then generates the full-disk layout and credentials and runs `archinstall --config … --creds … --silent`; everything else is fixed by the committed config — Phase 1 HOW decision |
| D-56 | Storage modes | Phase 1 supports **full-disk install only** (wipe the selected disk); installing into free space is deferred |
| D-57 | Root account | Root is locked (no root password); one sudo user is created during the install (confirms BASE-3) |
| D-58 | Partition layout | GPT: 1 GiB FAT32 ESP mounted at `/boot` + ext4 root mounted at `/` using the remaining space; no swap partition (zram only, D-32) — Phase 1 HOW decision |
| D-59 | Firmware and microcode | Device setup installs `linux-firmware` (meta package, pulls `linux-firmware-intel` with the iwlwifi 9560 and Intel Bluetooth firmware) plus `intel-ucode` — Phase 2 HOW decision |
| D-60 | Graphics stack | `mesa` + `vulkan-intel` (ANV) + `intel-media-driver` (iHD, UHD 620 / Gen9.5); no 32-bit graphics libraries — Phase 2 HOW decision |
| D-61 | Audio driver | Kernel-default HDA: `snd_hda_intel` + Realtek ALC3254; no SOF forcing (`snd-intel-dspcfg` default), no audio kernel parameters or quirks — Phase 2 HOW decision. Verified 2026-12-28: speakers, headphone jack and microphone work; the mixer needs `Master` 100 % and `Auto-Mute Mode` Disabled (PipeWire manages it from Phase 3) |
| D-62 | Bluetooth bring-up | Bluetooth must be enabled in the BIOS (Wireless Devices) — with it off the adapter does not enumerate. Enabled 2026-12-28 and verified: `hci0` (`8087:0aaa`, `btusb` + `btintel`, firmware `ibt-17-16-1`, BT 5.1), `rfkill` clean — Phase 2 HOW decision, verified |
| D-63 | Suspend mode | `s2idle` (kernel default, no `mem_sleep_default` parameter); `deep` (S3) remains the fallback if resume or standby drain is unsatisfactory — Phase 2 HOW decision, verified 2026-12-28: s2idle resume (wake via keyboard) and `deep` fallback both work |
| D-64 | Charge threshold policy | On `BAT0`, set `charge_control_end_threshold` = 80 only; leave `charge_control_start_threshold` at the firmware default (50). Applied and verified 2026-12-28 (persistence is the Phase 9 service). A replacement battery is on order — re-check the supply name and that both threshold files still exist after fitting it — Phase 2 HOW decision |
| D-65 | Touchpad scrolling | Natural scrolling on the touchpad (tap-to-click already D-41) — Phase 2 HOW decision |
| D-66 | Internal panel mode | `eDP-1` default mode 1920x1080@60 Hz (preferred; 48 Hz is the alternative), scale 1 — Phase 2 HOW decision |
| D-67 | External monitor rule | Default monitor rules cover all external connectors (`HDMI-A-1`, `DP-1`, `HDMI-A-2`): preferred mode, auto position, right of `eDP-1`, scale 1 — Phase 2 HOW decision |
| D-68 | Fingerprint reader | Not present on this unit — no fingerprint hardware detected; HW-DELL5300-8 closed as N/A |
| D-69 | Device package location | Intel/device packages (`intel-ucode`, `mesa`, `vulkan-intel`, `intel-media-driver`, `linux-firmware` meta) are listed in `hardware/dell-latitude-5300/dependencies/`, not in the common base — Phase 2 HOW decision |
| D-70 | Calendar popup | Month-calendar popup when the bar clock is clicked is a nice-to-have for later, not in v1 |
| D-71 | Fullscreen behaviour | While a window is fullscreen on a monitor, that monitor's bar and the dock are hidden and notification popups are suppressed (still recorded in history); OSD still shows over fullscreen |
| D-72 | Idle inhibit | hypridle respects application idle inhibitors: no screen blank, lock or suspend while an app inhibits idle (e.g. video/fullscreen playback); timeline resumes when released |
| D-73 | Window switcher | Alt+Tab cycles windows directly (Shift+Alt+Tab reverse), in addition to the Super+Tab overview |
| D-74 | Secrets service | gnome-keyring (Secret Service) runs in the session and is unlocked at PAM login so Google Chrome and libsecret apps store passwords without a separate prompt or plaintext fallback |
| D-75 | App theming | Dark/light preference, UI font, cursor and icon theme propagate to GTK and Qt apps (Chrome, Dolphin) via theme config and xdg-desktop-portal settings; app content itself is not styled |
| D-76 | Default apps / MIME | Default app associations (`xdg-open` / `mimeapps.list`) defined from a repo-owned stow package: HTTP/HTTPS + HTML → Chrome, directories → Dolphin; other types have no default in v1 |
| D-77 | Removable media | Inserted USB drives auto-mount via udisks2 and a shell notification offers to open the volume in Dolphin; unmount/eject from Dolphin |
| D-78 | Settings UI scope | In-shell settings UI adds touchpad & keyboard, date & time (timezone, 24-hour clock, NTP status), default apps/MIME, About/system info and accessibility alongside the shell/Hyprland preferences |
| D-79 | Power button | Power button press locks the session and suspends (same rule as lid close); holding it for a forced power-off remains firmware/logind behaviour |
| D-80 | Low-battery warning | Low-battery warning promoted to v1: shell notification at low and critical battery thresholds, thresholds configurable in one place |
| D-81 | Accessibility toggles | Settings UI accessibility options: reduce motion, larger text/font scale, high contrast, larger cursor; apply live across shell, Hyprland, greeter, hyprlock and apps; persisted |
| D-82 | OpenSSH in the base | `openssh` is installed in Phase 1 (listed in `common/archinstall/config.json` packages) so `ssh-keygen` and the OpenSSH client tools are available on every machine; `sshd` is not enabled (services list stays empty) — Phase 1 HOW decision |
| D-83 | Polkit agent | `hyprpolkitagent` — the official Hyprland project authentication agent; installed in Phase 3, started with the Hyprland session in Phase 4 — Phase 3 HOW decision |
| D-84 | Desktop portals | `xdg-desktop-portal` + `xdg-desktop-portal-hyprland` (official Hyprland backend) + `xdg-desktop-portal-gtk` (conventional fallback for the GTK file chooser and settings); installed in Phase 3, used once the Hyprland session sets `XDG_CURRENT_DESKTOP` in Phase 4 — Phase 3 HOW decision |
| D-85 | Audio stack packages | `pipewire` + `pipewire-audio` (audio codec support, not a meta package) + `pipewire-alsa` (ALSA `pipewire` PCM) + `pipewire-pulse` (PulseAudio replacement, pulls `libpulse` with `pactl`) + `wireplumber` + `alsa-utils` (runtime: `alsa-restore.service` restores the ALC3254 mixer quirk at boot, D-87); verification-only tools stay out of the manifests; no PipeWire JACK/32-bit client libraries in v1 — Phase 3 HOW decision (amended after the 2026-12-28 run: `pipewire-audio` does not pull `pipewire-alsa`/`pipewire-pulse`) |
| D-86 | Removable-media automount | `udisks2` (system service enabled in Phase 3) + `udiskie` (conventional minimal-WM automount helper) run as a systemd user service started with the session in Phase 4; the shell notification offering to open the volume in Dolphin is added with the shell (D-77) — Phase 3 HOW decision |
| D-87 | Audio mixer quirk persistence | The ALC3254 quirk (Master 100 %, Auto-Mute Mode Disabled — D-61) is applied and persisted by a device-overlay script, `hardware/dell-latitude-5300/scripts/audio-mixer.sh` (`amixer` + `alsactl store`, restored by `alsa-restore.service`), keeping the common core device-agnostic (D-02, D-15) — Phase 3 HOW decision |
| D-88 | Keyring PAM unlock timing | Phase 3 installs `gnome-keyring` and `libsecret` only; the PAM unlock (`pam_gnome_keyring`) is configured with the greetd PAM stack in Phase 5 (D-74) — Phase 3 HOW decision |
| D-89 | Audio verification in Phase 3 | `verify-system-services.sh` checks the PipeWire/WirePlumber user units and devices (`pactl`/`wpctl`), then runs a scripted routing test: a short `speaker-test` tone and a microphone capture with a measured peak through the `pipewire` ALSA device — the hardware itself was already verified in Phase 2 — Phase 3 HOW decision |
| D-90 | Bluetooth verification in Phase 3 | BlueZ + `bluez-utils` (`bluetoothctl`) + `libldac`; the adapter and unblocked `rfkill` state are checked automatically, and pairing, connect and disconnect are verified with `bluetoothctl` in the interactive `services-checks.sh` (a device is available) — Phase 3 HOW decision |
| D-91 | Phase 3 layout and verification plumbing | Common core files: `common/dependencies/system-services.txt`, `common/scripts/system-services.sh` (install/enable), `common/scripts/verify-system-services.sh` (automated checks), `common/scripts/services-checks.sh` (interactive checks); wired into `install.sh` and `verify.sh`; dated reports go to `docs/reports/` — Phase 3 HOW decision |
| D-92 | Session packages | `hyprland` from `extra` (tagged release, not `-git`); `common/dependencies/hyprland.txt` lists the session tools (`foot`, `grim`, `slurp`, `satty`, `wl-clipboard`, `libnotify`, `jq`, `brightnessctl`, `qt5-wayland`, `qt6-wayland`, `qt5ct`, `qt6ct`, `adwaita-cursors`, `adwaita-icon-theme`, `gsettings-desktop-schemas`, `stow`) and the Phase 3 session services (`hyprpolkitagent`, `xdg-desktop-portal-hyprland`, `udiskie`) so the component is self-contained; volume/mic/brightness keys drive `wpctl`/`brightnessctl` now (OSD with the shell, Phase 6) — Phase 4 HOW decision |
| D-93 | Keybind conflict | `Super+V` stays clipboard history (D-37, CLIP-2); toggle floating moves to `Super+Alt+Space` (also the dots-hyprland reference binding); `keybinds.md` updated — Phase 4 HOW decision |
| D-94 | Session start | Manual start from the TTY with `start-hyprland` (the 0.57 launcher; avoids the watchdog warning); greetd launches the same session in Phase 5 — Phase 4 HOW decision |
| D-95 | Hyprland config format and layout | Hyprland 0.57 loads Lua config: `~/.config/hypr/hyprland.lua` requiring `modules/{colors,env,monitors,input,decoration,animations,keybinds,autostart}.lua` in stow package `hypr`. Border colours isolated in `colors.lua` — static default Material 3 dark primary `#8FCFD9` at `0x55` alpha (D-36) until the shell theme service writes the wallpaper-derived palette live in Phase 6 (DESIGN-4). Blur `ignorealpha` in the mapping is `input_methods_ignorealpha` in 0.57. Monitor rules: `eDP-1` preferred `0x0` scale 1 (D-66); `HDMI-A-1`/`DP-1`/`HDMI-A-2` preferred `auto-right` scale 1 (D-03, D-67); catch-all fallback — Phase 4 HOW decision |
| D-96 | Window switcher binds | Alt+Tab cycles windows directly with `hl.dsp.window.cycle_next()`; Shift+Alt+Tab reverses (`next = false`) — plain binds (D-73) — Phase 4 HOW decision |
| D-97 | Screenshots | `~/.config/hypr/scripts/screenshot.sh region\|full\|window` — `slurp` + `grim`, active-window geometry from `hyprctl -j activewindow` + `jq`, saves `<date>_<time>_<mode>.png` to `~/Pictures/Screenshots/` (no auto annotation, D-52), `wl-copy` PNG to clipboard (D-42), `notify-send` with path (D-53; daemon in Phase 6, failure ignored). Binds: Print and Super+Shift+S region, Super+Print full screen, Super+Shift+Print active window (D-42). Run via `bash` (D-13) — Phase 4 HOW decision |
| D-98 | App appearance baseline | Stow package `theme`: GTK 3/4 `settings.ini`, `qt5ct`/`qt6ct` config — static dark default (Adwaita-dark, Adwaita icons/cursors 24, Rubik UI font); `hyprland.sh` applies gsettings (`color-scheme prefer-dark`, gtk-theme, icon-theme, cursor-theme/size, font-name); `QT_QPA_PLATFORMTHEME=qt6ct` and cursor env in `env.lua`. Live dark/light for apps follows with the shell theme service in Phase 6 (DESIGN-16, D-75) — Phase 4 HOW decision |
| D-99 | Session services wiring | `hyprpolkitagent` (`/usr/lib/hyprpolkitagent/hyprpolkitagent`) and `gnome-keyring-daemon --start --components=secrets` started from `hl.on("hyprland.start")` (D-83, D-74/D-88); `udiskie.service` enabled as a systemd user unit by `hyprland.sh` (D-86); portal preference `~/.config/xdg-desktop-portal/portals.conf` (`default=hyprland;gtk`, Screenshot/ScreenCast `hyprland`, FileChooser `gtk`) and `XDG_CURRENT_DESKTOP=Hyprland` in `env.lua` (D-84) — Phase 4 HOW decision |
| D-100 | Phase 4 layout and verification plumbing | Common core files: `common/dependencies/hyprland.txt`, stow packages `common/config/hypr/`, `common/config/theme/` and `common/config/udiskie/`, `common/scripts/hyprland.sh` (install + stow + appearance + udiskie), `common/scripts/verify-hyprland.sh` (automated static + live checks), `common/scripts/hyprland-checks.sh` (interactive checks); wired into `install.sh` and `verify.sh`; dated reports go to `docs/reports/` — Phase 4 HOW decision |
| D-101 | udiskie user unit | The Arch `udiskie` package ships no systemd unit (first Phase 4 run failed: `udiskie.service not found`), so the repo ships its own user unit in stow package `udiskie` (`~/.config/systemd/user/udiskie.service`: `ExecStart=/usr/bin/udiskie --automount --notify --no-tray`; `WantedBy=`/`PartOf=`/`After=graphical-session.target`); `hyprland.sh` stows the package, enables the unit (creating `graphical-session.target.wants/`) and starts it when run inside a running session. Hyprland starts `graphical-session.target` on login (manual `start-hyprland`, no UWSM — D-94); `WantedBy` pulls the unit in, `PartOf` propagates stop on logout. Dependencies need no ordering in the unit: `udisks2` is D-Bus activated and enabled at boot, `hyprpolkitagent` starts from the Hyprland config, and the notification daemon (Quickshell) arrives in Phase 6 (until then `--notify` has no server and is a no-op); `verify-hyprland.sh` checks `graphical-session.target` active, `udisks2` active+enabled, and `udiskie.service` active — Phase 4 HOW decision |
| D-102 | Phase 4 verification fixes | First verification runs exposed check bugs, not config bugs: `verify-hyprland.sh` (a) rounded eDP-1 refresh instead of flooring 59.99 to @59, (b) checked `XDG_CURRENT_DESKTOP` in a session client (`foot`) / `systemctl --user show-environment` instead of Hyprland's own environ (`hl.env()` applies to children), (c) accepted GNU stow folded directory symlinks (stow links `~/.config/hypr` as a directory symlink when the directory did not exist, so the files inside are not symlinks themselves); `hyprland-checks.sh` (a) takes section names or `--only test[,test]` (tiling, float, keys, touch, volume, brightness) so completed checks can be skipped, suffixing the report name for partial runs, (b) counts floating windows from both `hyprctl -j clients` and the text `floating: 1`, (c) reads brightness with `brightnessctl get` and accepts a change in either direction, (d) sets the sink to 50 % before the volume-key test because the vol-up bind is capped at 100 % — Phase 4 HOW decision |

## Proposed — confirm or amend

_None._

## Open

_None_ — all decisions needed before implementation are closed (O-09 resolved to D-51).

Rejected proposals: **P-19** (display "reset to defaults" action) — not wanted; display changes simply persist (D-43) and the saved state is edited in config if needed.

Resolved: **O-01 → D-29**, **O-02 → D-30**, **O-03 → D-31**, **O-04 → D-32**, **O-05 → D-33**, **O-06 → D-38**, **O-07 → D-49**, **O-08 → D-28**, **O-09 → D-51**, **O-10 → D-50**, **O-11 → D-34**, **O-12 → D-35**, **P-06 → D-42**, **P-07 → D-43**, **P-09 → D-44**, **P-10 → D-45**, **P-14 → D-46**, **P-15 → D-47**, **P-18 → D-48**; **P-19 rejected**.

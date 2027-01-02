# Install guide

How to build a machine from the official Arch ISO using this repo — the step-by-step, commands-first counterpart to [roadmap.md](roadmap.md).

**Status:** Phases 1–5 (Arch base install, hardware enablement, system services, Hyprland session, greeter and login) are implemented and verified on the Dell Latitude 5300 (`bash verify.sh` all PASS; reports in `docs/hardware/dell-latitude-5300/reports/` and `docs/reports/`). Phase 6 (Quickshell shell core) is done and verified on the Dell (2026-12-29: `verify-shell.sh` 214/0, `verify-greeter.sh` 89/0, full `shell-checks.sh` 52/0/0 with MEDIA-1…4 deferred — no MPRIS player yet, D-124) (D-112…D-124, [docs/how/06-shell-core.md](how/06-shell-core.md)); its top bar was then rebuilt to match the dots-hyprland bar (2026-12-30, D-170: hug/float/plain geometry, grouped panels, resource rings, workspace icons, indicator cluster, `verify-shell.sh` 245/0, [docs/how/06-shell-core.md](how/06-shell-core.md#dots-hyprland-bar-parity-d-170)). Phase 7 (control center and menus) is done and verified on the Dell (2026-12-29: `verify-control-center.sh` 249/0, all interactive sections PASS; D-125…D-145, [docs/how/07-control-center.md](how/07-control-center.md)). Phase 8 (dock) is done and verified on the Dell (2026-12-29: `verify-dock.sh` 138/0, `dock-checks.sh evidence` 8/8, guided `dock-checks.sh dock` 7 PASS / 0 FAIL / 0 SKIP after D-153 fixed class-less windows; outside-click menu dismissal D-155, slide/menuItem fix D-156, dots-hyprland-style rework D-157; D-146…D-157, [docs/how/08-dock.md](how/08-dock.md)). Phase 9 (power, idle and lock) is done and verified on the Dell (2026-12-29/30: `verify-power.sh` 71/0, `verify-idle.sh` 95/0, `power-checks.sh evidence` 12/12, `idle-checks.sh evidence` 14/14, threshold re-apply 100→80, guided `power-checks.sh power` 7/0/0 and the idle guided checks PASS; D-158…D-168, [docs/how/09-power-idle.md](how/09-power-idle.md)). Phase 10 (packaging) is in progress: the AUR helper yay is installed from the AUR by the setup and runs first on the installed system before Phase 2 (D-177, supersedes D-169, [docs/how/10-packaging.md](how/10-packaging.md), `verify-yay.sh` 14/0 on the Dell 2026-12-30); the default apps component installs Google Chrome from the AUR (D-299, `apps.sh` / `verify-apps.sh`), the `mimeapps.list` stow package is next. Phase 12 (Files) is implemented in the repo (D-287…D-291, [docs/how/12-files.md](how/12-files.md)): `common/scripts/files.sh` installs `common/dependencies/files.txt`, stows the `files` package (files-open.sh, files.desktop, FileManager1 service), sets Files as the directory handler, updates the dock pin to `files` and removes Dolphin/Konsole and the KDE/Qt theming stack (D-248/FILES-64). Run it after the earlier phases, then `verify-files.sh` and `files-checks.sh`. Phase 11 is documented in the roadmap. The Settings UI Interface tab now matches
 dots-hyprland (D-205): run `bash common/scripts/shell.sh` and
 `bash common/scripts/control-center.sh` as root to install the new
 `imagemagick`/`swappy`/`python-opencv`/`python-numpy`/`curl`/`file` packages,
 restow `quickshell`+`hypr` and restart the shell.

## What you need

- A machine to install on (UEFI, x86-64).
- A USB stick with the official **Arch Linux ISO** — [archlinux.org/download](https://archlinux.org/download/), written with `dd` or Ventoy.
- This repo on the live system — either cloned over the network during the install, or copied to a second USB stick.
- The device's own notes under [`docs/hardware/<device>/`](hardware/README.md) for machine-specific prep and quirks. Current device: [Dell Latitude 5300](hardware/dell-latitude-5300/README.md).

> **Anything on the target disk will be destroyed.** The Phase 1 installer wipes the whole disk.

## Before you boot

Do this on the device, before starting the installation:

- **BIOS:** UEFI boot mode, **Bluetooth enabled** (on the Dell it does not enumerate with Bluetooth off — D-62), and no boot-order entry for the old OS that you care about.
- **Secure Boot:** not required by this setup; leave it disabled unless the ISO boots with it on.
- Read the device's *Known points of attention* in `docs/hardware/<device>/README.md`.

## Phase 1 — Arch base install

### 1. Boot the ISO in UEFI mode

At the firmware boot menu, pick the UEFI entry for the USB stick. In the live shell, confirm:

```bash
test -d /sys/firmware/efi && echo UEFI
```

### 2. Connect the network

archinstall needs internet for packages.

```bash
iwctl
station list
station wlan0 get-networks
station wlan0 connect <SSID>
exit
ping -c 1 archlinux.org
```

Use the wired interface instead if you have one (it works automatically).

### 3. Get the repo

```bash
pacman -Sy --needed git
git clone https://github.com/davidaik/my-arch-linux.git my-arch-linux
cd my-arch-linux
```

No network yet, or no git? Copy this repo from a USB stick instead and `cd` into it.

Optional: run the machine checks available from the live environment and record them in the device's `inventory.md` — see the checks column in `docs/hardware/<device>/inventory.md`.

### 4. Run the base installer

```bash
bash install.sh
```

It asks only for:

| Prompt | Notes |
| --- | --- |
| Target disk | A whole disk like `/dev/nvme0n1` — **wiped** |
| Username | `sudo` user; root stays locked |
| Password | Entered twice, not echoed |
| Hostname | Default `arch` |
| Timezone | Default `UTC`, e.g. `Asia/Kolkata` |

Then it generates the layout (GPT, 1 GiB FAT32 ESP at `/boot`, ext4 root at `/`), validates the config with `archinstall --dry-run`, prints a summary and asks you to type the disk path to confirm. Everything else — kernel `linux`, systemd-boot, zram swap, no encryption, NetworkManager, `en_US.UTF-8`, keymap `us`, NTP, `openssh` — is fixed by [`common/archinstall/config.json`](../common/archinstall/config.json) (D-29…D-33, D-45, D-54…D-58, D-82).

### 5. Reboot and verify

```bash
reboot
```

Log in at the TTY as the user you created. The installed system uses NetworkManager and has no Wi-Fi profile yet, so connect first:

```bash
nmcli device wifi list
nmcli device wifi connect "<SSID>" --ask
ping -c 1 archlinux.org
```

The repo was only on the live ISO, so get it back onto the installed system (clone it again over the network, or copy it from a USB stick), then run the verification script:

```bash
sudo pacman -S --needed git
git clone https://github.com/davidaik/my-arch-linux.git my-arch-linux
cd my-arch-linux
bash verify.sh
```

`verify.sh` runs `common/scripts/verify-base.sh` — non-destructive, prints PASS/FAIL for every BASE check and exits non-zero if anything fails. It checks UEFI boot, the FAT32 ESP at `/boot`, ext4 root, zram-only swap, systemd-boot, kernel cmdline (`root=PARTUUID=`, no `resume=`), essential packages, locale `en_US.UTF-8`, keymap `us`, NTP sync, NetworkManager, `ping archlinux.org`, the `wheel` and `input` groups (the user is created in `input` for the on-screen keyboard's `ydotoold` `/dev/uinput` access — D-227…D-231), `sudo`, and that root is locked. It prompts once for your password (sudo checks) and needs the network for the ping.

To inspect a check by hand, the equivalent commands are:

```bash
lsblk -f && findmnt /boot /                 # FAT32 ESP at /boot, ext4 at /
bootctl status && cat /proc/cmdline         # systemd-boot; no resume=
free -h                                     # zram swap, no swap partition
localectl status && cat /etc/locale.conf    # keymap us, en_US.UTF-8
timedatectl                                 # clock synchronized
ping -c 3 archlinux.org && sudo -v          # network + sudo
sudo passwd -S root                         # root locked (L)
```

All checks passing means Phase 1 is done — the BASE acceptance criteria in [base-system.md](what/base-system.md) are met.

## AUR helper — yay (first step on the installed system, D-169)

Everything from here on runs on the installed system. Start with the AUR helper,
which later phases need for AUR packages (e.g. `google-chrome` in Phase 10):

```bash
bash common/scripts/yay.sh   # or: bash install.sh (runs this before Phase 2)
```

It installs the build toolchain (`base-devel`, `go`, `git` — `common/dependencies/yay.txt`), clones the AUR `yay` package (`https://aur.archlinux.org/yay.git`) into a throwaway temp directory, builds it with `makepkg`, and installs the package with `pacman -U`. Yay is not packaged with the repo; nothing is left behind in the checkout. It skips the build when yay is already installed, so re-running is safe; needs sudo (and the network for the AUR clone). Verify with:

```bash
bash common/scripts/verify-yay.sh
```

`verify-yay.sh` checks that no yay package is shipped in the repo, that `yay.sh` clones the AUR and builds in a temp dir, the toolchain, that `yay` is installed and runs, and that `install.sh`/`verify.sh` wire the component in. Report: `docs/reports/<date>-verify-yay.txt`.

## After Qt updates — rebuild Quickshell (D-315)

Arch does not always rebuild `quickshell` for a new Qt patch release, and the
shell may then crash. After a system update that brings a new Qt:

```bash
bash common/scripts/rebuild-quickshell.sh   # does nothing when the versions match
```

Then log out and back in. `install.sh` runs it as its last step, and
`verify-shell.sh` fails when a rebuild is needed.

## Phase 2 — Hardware enablement (Dell Latitude 5300)

On the installed system, from the repo checkout and connected to the network
(yay from the step above is already installed if you ran `bash install.sh`):

### 1. Install the device packages and apply the charge threshold

```bash
bash hardware/dell-latitude-5300/scripts/hardware.sh   # or: bash install.sh
```

Installs the device package list (`linux-firmware`, `intel-ucode`, `mesa`, `vulkan-intel`, `intel-media-driver` — D-59, D-60, D-69) and sets `BAT0/charge_control_end_threshold` to 80 (D-64). Idempotent; needs sudo; prompts for network if needed. Saves its output to `docs/hardware/dell-latitude-5300/reports/<date>-hardware.txt`.

### 2. Collect the current hardware facts

```bash
bash hardware/dell-latitude-5300/scripts/inventory.sh
```

Prints the current value behind every row of [`docs/hardware/dell-latitude-5300/inventory.md`](hardware/dell-latitude-5300/inventory.md) — compare with the recorded facts and update any row that changed (e.g. after the battery replacement). Read-only for the system, no root needed; saves its output to `docs/hardware/dell-latitude-5300/reports/<date>-inventory.md`.

### 3. Verify

```bash
bash verify.sh
```

`verify.sh` runs Phase 1 (`verify-base.sh`) and, on a Dell Latitude 5300, Phase 2 (`hardware/dell-latitude-5300/scripts/verify-hardware.sh`) — PASS/FAIL per automated check. It also lists the manual checks; the Phase 2 part saves its output to `docs/hardware/dell-latitude-5300/reports/<date>-verify-hardware.txt`.

All five Phase 2 scripts write dated reports under `docs/hardware/dell-latitude-5300/reports/` when run from a repo checkout — commit them (and pull them to another machine) so the run can be reviewed. Re-running a script on the same day overwrites that day's report; `NO_REPORT=1` skips writing and `REPORT_DIR=<dir>` writes elsewhere.

### 4. Interactive manual checks

```bash
bash hardware/dell-latitude-5300/scripts/manual-checks.sh
```

Interactive guide for the checks that cannot be fully automated: optional GPU runtime (`vainfo`/`vulkaninfo`; offers to install the one-off tools), audio (speaker tone, headphone jack, microphone record/playback), suspend/resume on s2idle (and optional `deep` fallback), Fn key capture for volume/mic-mute/brightness, brightness control, external monitor hotplug, touchscreen/touchpad input capture and the battery replacement re-check. It runs the commands, asks what only you can observe, allows skipping any step and records PASS/FAIL/SKIP. Needs sudo once (suspend, brightness, input capture, journal). Its output is saved to `docs/hardware/dell-latitude-5300/reports/<date>-manual-checks.txt`.

If the audio check fails (speakers silent or microphone captures nothing), run the audio diagnosis:

```bash
bash hardware/dell-latitude-5300/scripts/audio-checks.sh
```

It dumps the cards, devices, ALC3254 codec state and mixer controls, applies sane mixer settings (unmute Master/Speaker/Headphone/Capture, unmute the internal microphone, disable Auto-Mute), lists processes holding `/dev/snd/*` and the kernel snd/hda messages, plays a speaker tone (offering `sudo alsactl init` and a retest if it fails) and records 5 seconds from the microphone, reporting the measured signal peak — silence is a FAIL. If capture stays silent, check that the microphone is enabled in the BIOS. Its output is saved to `docs/hardware/dell-latitude-5300/reports/<date>-audio-checks.txt`.

Manual equivalents if you prefer to run them by hand:

- **Audio** — speaker playback, headphone jack detection, microphone recording (with PipeWire in Phase 3, or one-off `alsa-utils` via `speaker-test` / `arecord` / `aplay` before that).
- **Suspend/resume** — `systemctl suspend`, then wake via lid, keyboard and power button; check `journalctl -b` after resume. `deep` (S3) is the fallback if s2idle is unsatisfactory (D-63).
- **Fn keys** — `sudo pacman -S --needed libinput-tools`, press volume, mic-mute and brightness keys, record the key codes; brightness must move `/sys/class/backlight/intel_backlight/brightness`.
- **External monitor** — plug one in, check `/sys/class/drm/*/status` and note the connector name (`HDMI-A-1`, `DP-1`, `HDMI-A-2`, D-67).
- **Battery replacement** — after fitting the new battery, re-check health, supply name and both threshold files (D-64).

Close the phase by updating `inventory.md`, the device `README.md`, the roadmap statuses and `docs/how/02-hardware.md` (roadmap rules).

## Phase 3 — System services

On the installed system, from the repo checkout and connected to the network:

### 1. Install and enable the services

```bash
bash common/scripts/system-services.sh   # or: bash install.sh (Phase 2, then Phase 3)
```

Installs `common/dependencies/system-services.txt` (NetworkManager, BlueZ + `bluez-utils` + `libldac`, PipeWire + `pipewire-audio` + `pipewire-alsa` + `pipewire-pulse` + WirePlumber + `alsa-utils`, `hyprpolkitagent`, the portals, `gnome-keyring` + `libsecret`, `udisks2` + `udiskie` — D-83…D-90), enables NetworkManager, Bluetooth, udisks2 and `systemd-timesyncd` at boot, clears a Bluetooth rfkill soft-block, applies the Dell ALC3254 audio-mixer quirk (`audio-mixer.sh`, D-87) and enables the PipeWire/WirePlumber user units for your user. Idempotent; system steps use sudo. Saves its output to `docs/reports/<date>-system-services.txt`.

### 2. Verify

```bash
bash verify.sh   # Phase 1, Phase 2 and Phase 3 checks
# or: bash common/scripts/verify-system-services.sh
```

`verify-system-services.sh` checks the service packages and units (system and user), the NetworkManager connection, the Bluetooth adapter and rfkill state, the PipeWire devices, then runs a short audio routing test through PipeWire (a 1-second tone and a 3-second microphone recording with a measured peak — make a sound during the recording). Output is saved to `docs/reports/<date>-verify-system-services.txt`.

### 3. Interactive checks

```bash
bash common/scripts/services-checks.sh
```

Guides the checks that need a person: the Wi-Fi overview (active connection, stored profiles), Bluetooth pairing/connect/disconnect with `bluetoothctl` (put the device in pairing mode; the script scans and lists what it found — pick a device by list number, MAC or name), the Bluetooth rfkill soft-block/unblock toggle and the headphone plug/unplug hotplug check (AUD-3). Output is saved to `docs/reports/<date>-services-checks.txt`.

Phase 3 is closed — verified on the Dell Latitude 5300 on 2026-12-28 (`verify-system-services.sh` 22/22 PASS, `services-checks.sh` 13/13 PASS; outcome in [docs/how/03-system-services.md](how/03-system-services.md#outcome), reports in `docs/reports/`).

## Phase 4 — Hyprland session

On the installed system, from the repo checkout and connected to the network:

### 1. Install the session and stow the configuration

```bash
bash common/scripts/hyprland.sh   # or: bash install.sh (Phase 2, Phase 3, then Phase 4)
```

Installs `common/dependencies/hyprland.txt` (Hyprland 0.57 from `extra`, `foot`, `starship`, `grim` + `slurp` + `satty`, `wl-clipboard`, `libnotify`, `jq`, `brightnessctl`, Qt Wayland/theme packages, `adw-gtk-theme`, `plasma-integration`, `breeze`/`breeze-icons`, `kvantum`/`kvantum-qt5`, `kitty`, `dolphin`, `konsole`, `stow` — D-92, D-187, D-244, D-241) and the AUR packages `darkly-bin` and `breeze-plus` from `common/dependencies/hyprland-aur.txt` through yay (D-245), links the stow packages `hypr` (Lua config in `~/.config/hypr/`, screenshot helper, portal preference), `theme` (adw-gtk3/GTK colours, Kvantum MaterialAdw/Colloid, Dolphin/Konsole/kitty configs, `darklyrc`, Chrome/VS Code flags; stowed `--no-folding` so generated `gtk.css`/kitty theme can live beside the stowed configs — D-184, D-187), `udiskie` (its user unit, since the Arch package ships none — D-101), `starship` (dots-hyprland prompt config `~/.config/starship.toml` — D-241) and `bash` (repo-owned `~/.bashrc` with the starship init hook; a pre-existing `~/.bashrc` is backed up once to `~/.bashrc.before-my-arch-linux` — D-241) into `$HOME` (D-13, D-95, D-98), creates `~/Pictures/Screenshots`, applies the dark app appearance with `gsettings` (`adw-gtk3-dark`, D-75, D-187) and enables the `udiskie` user unit, which `graphical-session.target` pulls in with the session (D-86). Idempotent. Saves its output to `docs/reports/<date>-hyprland.txt`.

### 2. Start Hyprland from the TTY

```bash
start-hyprland
```

`Super+Return` opens `foot`. The config is the repo's stow package: monitors (`eDP-1` preferred 1920x1080@60 scale 1; external monitors to the right — D-03, D-66, D-67), input `us` with touchpad tap-to-click and natural scrolling (D-12, D-41, D-65), design-system decorations/animations (18 px rounding, squircle 2.5, gaps 4/5, blur, shadows), the keybind skeleton (Alt+Tab / Shift+Alt+Tab, Super+Alt+Space float, screenshots on `Print`, `Super+Shift+S`, `Super+Print`, `Super+Shift+Print`) and autostart of `hyprpolkitagent` and gnome-keyring's secrets daemon (D-83, D-88, D-94…D-99). The shell, OSD, clipboard history and hypridle/hyprlock arrive in Phases 6 and 9.

### 3. Verify — inside the session

From a terminal in the session (e.g. `foot`):

```bash
cd ~/my-arch-linux
bash common/scripts/verify-hyprland.sh
# or: bash verify.sh (Phases 1–4; the live Phase 4 checks run inside the session)
```

`verify-hyprland.sh` checks the packages, stow symlinks, tools (incl. `starship`), static configuration, starship config/bashrc hook and dark appearance, then (inside a running session) `hyprctl configerrors`, the monitors, live options (`input.kb_layout` us, `decoration.rounding` 18, `rounding_power` 2.5, gaps 4/5, border 1, blur size 10/passes 3), `XDG_CURRENT_DESKTOP`, a `grim` capture, the `wl-copy`/`wl-paste` clipboard round-trip, `hyprpolkitagent` and `udiskie`. Outside a session it checks the static setup only and exits non-zero. Output is saved to `docs/reports/<date>-verify-hyprland.txt`.

### 4. Interactive checks

```bash
bash common/scripts/hyprland-checks.sh
```

Walks through the Phase 4 acceptance checks that need a person: tiling/floating and the window/workspace keybinds, external monitor hotplug, each screenshot keybind (new PNG in `~/Pictures/Screenshots/` + `image/png` on the clipboard — the notification arrives with the shell in Phase 6), the polkit prompt (`pkexec`), the portal file chooser, USB auto-mount, touch/tap and touchpad, and the volume/mic/brightness keys. Run only parts of it with section names (`monitors windows screenshots clipboard polkit media input appearance`) or `--only tiling,float,keys,touch,volume,brightness`; partial runs write a suffixed report. Output is saved to `docs/reports/<date>-hyprland-checks.txt`.

Phase 4 is closed — verified on the Dell Latitude 5300 on 2026-12-28 (`verify-hyprland.sh` 73/73 PASS, `hyprland-checks.sh` all sections PASS; outcome in [docs/how/04-hyprland.md](how/04-hyprland.md#outcome), reports in `docs/reports/`).

## Phase 5 — Greeter and login

### 1. Install the greeter and enable greetd

```bash
bash common/scripts/greeter.sh   # or: bash install.sh (Phase 2, 3, 4, then 5)
```

Installs `common/dependencies/greeter.txt` (`greetd`, `quickshell`, `cage`, `gnome-keyring`, the Material Symbols Rounded and JetBrains Mono NF fonts, `fontconfig` — D-103, D-106), installs Google Sans Flex, Readex Pro, Space Grotesk, Rubik and Twemoji from the repo's `common/assets/fonts/` (with their licenses) into `/usr/local/share/fonts/greeter/` and the Twemoji fallback `75-twemoji.conf` into `/etc/fonts/conf.d/` (D-171, D-185), deploys the Quickshell greeter to `/etc/xdg/quickshell/greeter/` (from `common/config/quickshell/.config/quickshell/greeter/`), writes `/etc/greetd/config.toml` (`cage -s -- quickshell -c greeter` as user `greeter`, no auto-login — D-104), adds `pam_gnome_keyring` to `/etc/pam.d/greetd` and writes `/etc/pam.d/greetd-greeter` (keyring unlocked at login — D-74, D-88, D-105), installs `/etc/polkit-1/rules.d/49-greeter-power.rules` for the greeter's power actions (D-107), sets `graphical.target` as default target and enables `greetd.service`. Idempotent; does not start greetd. Saves its output to `docs/reports/<date>-greeter.txt`.

### 2. Reboot into the greeter

```bash
sudo systemctl reboot
```

The greeter appears on tty1: hostname, your user account, the password field, the Session list with **Hyprland** preselected and Suspend / Restart / Shut down buttons (confirmation dialog first). KDE/Plasma session entries are hidden from the list (D-235), and the Session selector itself is hidden when only one session is installed (D-236 — normally only Hyprland). Keyboard-only works (Tab/arrows, Enter to log in), mouse and touch work; there is no on-screen keyboard (D-50). A wrong password shows an inline error, clears and refocuses the field and lets you retry (LOGIN-3). The correct password starts Hyprland as your user; logging out returns to the greeter (LOGIN-8).

### 3. Verify — inside the session

From `foot` (`Super+Return`) in Hyprland:

```bash
cd ~/my-arch-linux
bash common/scripts/verify-greeter.sh
# or: bash verify.sh (Phases 1–5; the live checks need a session started through the greeter)
```

`verify-greeter.sh` checks the packages, fonts, the deployed greeter copy (identical to the repo, world-readable), `/etc/greetd/config.toml`, the PAM stacks, the polkit rule, greetd enabled, `graphical.target` and the greeter user, plus static properties of the greeter QML. Inside a session started through the greeter it also checks greetd active, journal errors, `loginctl` session type `wayland` and the login keyring `Locked=false` (PAM unlock). Output is saved to `docs/reports/<date>-verify-greeter.txt`.

### 4. Interactive checks

```bash
bash common/scripts/greeter-checks.sh evidence powerauth          # automated, inside the session
bash common/scripts/greeter-checks.sh --install-test-session      # temporary second session for the selector test
# do the printed steps at the greeter (wrong password, retry, login, logout, session
# list/test session, keyboard-only, touch, power actions), log back in through the greeter, then:
bash common/scripts/greeter-checks.sh greeter sessions power
```

`greeter-checks.sh` runs the automated evidence checks, the greeter-user polkit authorisation check (`pkcheck`, sudo once) and records your observations for appearance, wrong password/retry, correct login, logout, keyboard-only, touch, session selector (with the temporary `cage -- foot` test session) and power actions. Output is saved to `docs/reports/<date>-greeter-checks.txt`.

Phase 5 is closed — verified on the Dell Latitude 5300 on 2026-12-29 (`verify-greeter.sh` 83/83 PASS, `greeter-checks.sh evidence powerauth` 9/9 PASS, `greeter-checks.sh greeter sessions power` 12/12 PASS; outcome in [docs/how/05-greeter.md](how/05-greeter.md#outcome), reports in `docs/reports/`).

## Phase 6 — Shell core (Quickshell)

### 1. Install the shell and re-login

```bash
bash common/scripts/shell.sh   # or: bash install.sh (Phase 2, 3, 4, 5, then 6)
```

Installs `common/dependencies/shell.txt` (`quickshell`, `qt6-5compat` (dots ripple effects, D-193), `upower`, `power-profiles-daemon`, `cliphist`, `wl-clipboard`, `playerctl`, `libnotify` — D-117), enables and starts `upower.service` and `power-profiles-daemon.service`, stows the `quickshell` package (shell QML with the shared design-token module and widgets inside its config root — D-121 — and the greeter) and `hypr` (Phase 6 keybinds, autostart, media-keys/shell-start scripts), creates `~/.config/quickshell-state/` with `dnd`/`theme` defaults. Idempotent. Saves its output to `docs/reports/<date>-shell.txt`.

Log out and back in (`hyprctl dispatch 'hl.dsp.exit()'`, then log in through the greeter) so the session autostart runs `~/.config/hypr/scripts/shell-start.sh` and the cliphist watchers. To start the shell in the running session without logging out: `bash ~/.config/hypr/scripts/shell-start.sh >/dev/null 2>&1 &`.

The top bar appears on every active monitor in the dots-hyprland style (D-170): a 40 px surface, default **hug** (full width, 23 px rounded bottom corners), with **float**, **plain** and **islands** (separate pills without a bar background, D-324; smaller with "Compact Islands", D-331) selectable in Settings → Bar → Style (D-20). Left: the sparkle logo button (opens the launcher), the workspace slots (active pill, merged occupied pill, biggest-window app icon or dot) and a two-line active window (app id + title). Centre: clock (time • date), and to its right a notification icon with an unread dot (or the DND icon) while there are unread notifications or DND is on (D-312). Right (D-309): tray icons, media ("Title • Artist", only while something plays or is paused and until you dismiss it in the control center — D-310) + RAM/CPU resource rings and the network speed (upload or download, whichever is higher; its arrow is solid, the other dimmed — D-347; hover it for both speeds and the totals since startup, D-348; hover the rings for temperature, clock speed, fan, available memory and the apps using the most, D-358), and the status group with 26 px util buttons (screenshot, recording, dark/light, power-profile cycle), the indicator cluster (muted volume/mic, keyboard layout, network, Bluetooth) and, rightmost, a battery bar (hover it for the tooltip: time to empty/full, charge/discharge rate, health — D-178); the whole status group (except its util buttons) opens the control center, which has Networks/Devices/Audio/Displays/History entries for the dedicated panels. The clock and the notification icon open the calendar and notifications panel (D-311). Hover the bar edges for the scroll hint; the wheel changes brightness (left) and volume (right).

Keybinds: **Super+Space** launcher, **Super+Tab** overview, **Super+V** clipboard history, **Super+/** keybind cheatsheet, **Super+N** calendar and notifications, **Super+C** control center; **Esc** closes an open panel or overlay without taking the key from the focused app (D-123). Volume/mic/brightness keys show the OSD, media keys control the active MPRIS player, and `notify-send` shows popups; a fullscreen window hides that monitor's bar and suppresses popups (recorded in history).

### 2. Verify — inside the session

From `foot` (`Super+Return`) in Hyprland:

```bash
cd ~/my-arch-linux
bash common/scripts/verify-shell.sh
# or: bash verify.sh  (Phases 1–6; the live shell checks need a running session with the shell)
```

`verify-shell.sh` checks the packages, tools, services (`upower`, `power-profiles-daemon`), stow symlinks, the shared token module `Tokens.js` + `Theme.qml` and widget primitives, the static properties of every shell surface (bar, fullscreen hiding, launcher, notifications, OSD, overview, cheatsheet, media, clipboard), the Phase 6 keybinds and scripts. Inside the session it also checks the `quickshell -c shell` process, `qs -c shell ipc show`/`state`, notification daemon ownership (and no other daemon), one `quickshell-bar` layer surface per monitor and the cliphist watchers. Output is saved to `docs/reports/<date>-verify-shell.txt`.

### 3. Interactive checks

```bash
bash common/scripts/shell-checks.sh
# or only some sections:
bash common/scripts/shell-checks.sh evidence bar notifications
```

`evidence` is automated; the guided sections (`bar launcher notifications osd overview cheatsheet media clipboard fullscreen`) print observation steps and record your p/f/s answers. Output is saved to `docs/reports/<date>-shell-checks.txt`. Record the outcome in [docs/how/06-shell-core.md](how/06-shell-core.md#outcome).

## Phase 7 — Control center and menus

```bash
bash common/scripts/control-center.sh
```

Installs `common/dependencies/control-center.txt` (`matugen`, `python-pillow`, `tesseract`, `tesseract-data-eng`, `translate-shell`, `wf-recorder`, `xdg-utils`, plus the services/tools the menus use — D-125; the shell's Background layer renders the wallpaper since D-201, hyprpaper removed), stows `quickshell`, `hypr`, `matugen` and the new `foot` package and stows `theme` `--no-folding` (old Qt stow symlinks removed — D-131; GTK CSS generated beside `settings.ini` — D-184), copies the bundled wallpapers to `~/.local/share/wallpapers`, creates the `~/.config/quickshell-state/` defaults (`settings.json` with the palette/terminal/background keys, `monitors.json`, `recording.json`, `shell.json`; old hyprpaper state and symlink removed), generates the first wallpaper-derived palette (scheme/accent aware) and installs the generated GTK/Hyprland/KDE/fuzzel/foot outputs while applying the appearance (the generated foot/kitty colours also map the starship prompt's 256-colour indices 232…255 to the Material palette roles — D-242). Idempotent. Saves its output to `docs/reports/<date>-control-center.txt`. Log out and back in (or `hyprctl reload; bash ~/.config/hypr/scripts/session-apply.sh`) so the new keybinds, the shell background and session-apply start. `control-center.sh` also installs `ydotool` and adds the user to the `input` group when missing (a fresh install already has it from `base.sh`, D-231), fixes `/dev/uinput` to `input:660` and enables `ydotool.service` for the on-screen keyboard (D-227…D-230). If it reports the `input` group was just added, log out and back in (or reboot) before `ydotool.service` can start.

The bar buttons now open the real control center, Wi-Fi, Bluetooth and audio panels; **Super+Comma** opens Settings (monitors are under Display, D-327), **Super+Shift+W** the wallpaper selector, **Ctrl+Super+Shift+D** toggles dark/light, **Super+Shift+X** OCRs a region to the clipboard, **Super+Shift+T** translates a region, **Super+Shift+R** opens the recording chooser or stops a recording (D-126…D-134).

```bash
bash common/scripts/verify-control-center.sh   # inside the session for the live checks
bash common/scripts/control-center-checks.sh   # interactive: cc wifi display audio bluetooth theme ocr rec settings
```

Reports: `docs/reports/<date>-verify-control-center.txt`, `docs/reports/<date>-control-center-checks.txt`.

## Phase 8 — Dock

```bash
bash common/scripts/dock.sh
```

The dock is a Quickshell surface inside the existing shell config package, so `dock.sh` installs no packages (`common/dependencies/dock.txt` — D-146): it restows `quickshell` (linking `Dock.qml` and `DockMenuItem.qml`), writes the default pinned apps into `~/.config/quickshell-state/settings.json` (`pinnedApps`: `foot`, `google-chrome`, `org.kde.dolphin` — desktop entry ids, normalized from an older `.desktop` list; D-146, D-151), reports which default pins resolve to installed apps (Chrome and Dolphin are skipped until Phase 10 packages them — D-149), and saves its output to `docs/reports/<date>-dock.txt`. Restart the shell so it loads the dock (the `shell-start.sh` loop restarts it automatically while Hyprland runs — D-114):

```bash
pkill -f 'quickshell -c shell'
# or log out and back in
```

Move the pointer to the bottom edge of the primary display to reveal the dock; it hides when the pointer leaves. Left click launches a stopped app or focuses/cycles its windows, hover shows the app name, right click opens the pin/unpin + close-all-windows menu, and the dock stays hidden while a window is fullscreen on that monitor (DOCK-1…7, D-71).

```bash
bash common/scripts/verify-dock.sh           # inside the session for the live checks
bash common/scripts/dock-checks.sh evidence  # automated evidence section
bash common/scripts/dock-checks.sh dock      # interactive: DOCK-1…7 with the pointer
```

Reports: `docs/reports/<date>-verify-dock.txt`, `docs/reports/<date>-dock-checks-evidence.txt`, `docs/reports/<date>-dock-checks-dock.txt` (the guided section).

## Phase 9 — Power, idle and lock

### 1. Install power and idle/lock

```bash
bash common/scripts/power.sh
bash common/scripts/idle.sh      # or: bash install.sh (Phases 1–9)
```

`power.sh` installs `common/dependencies/power.txt` (`power-profiles-daemon`, `upower`, `libnotify` — D-158), ensures `upower.service` and `power-profiles-daemon.service` are enabled and active, installs the charge-threshold service (`/usr/local/lib/my-arch-linux/battery-charge-threshold.sh` + `/etc/systemd/system/battery-charge-threshold.service` — 80 %, applied at boot and re-applied after every resume, a no-op on batteries without `charge_control_end_threshold`, D-159), adds the low-battery thresholds to `~/.config/quickshell-state/settings.json` (`batteryLowThreshold` 15 %, `batteryCriticalThreshold` 7 % — D-160) and restows `quickshell` (`BatteryAlert.qml`).

`idle.sh` installs `common/dependencies/idle.txt` (`hypridle`, `hyprlock` — D-161, D-162), restows `hypr` (`hypridle.conf`, `hyprlock.conf`, `scripts/lid.sh`, `scripts/idle-dpms.sh`, the Super+L and lid switch binds, the `hypridle` autostart), writes the logind drop-in `/etc/systemd/logind.conf.d/90-my-arch-linux.conf` (logind ignores the lid — Hyprland owns the D-41 rule; power button = suspend, long press = poweroff — D-163), ensures `/etc/pam.d/hyprlock` (the `hyprlock` package ships it; otherwise written) and generates `~/.config/quickshell-state/hyprlock-colors.conf` from the active palette. Idempotent; system steps use sudo. Reports: `docs/reports/<date>-power.txt`, `docs/reports/<date>-idle.txt`.

Restart the shell (`pkill -f 'quickshell -c shell'`) so it loads `BatteryAlert.qml`; reload Hyprland and start hypridle now, or log out and back in (`hyprctl reload; bash ~/.config/hypr/scripts/idle-apply.sh`).

Behaviour: PPD stays the only power-profile manager, switched from the control center with the bar indicator following (POWER-1/2); charge threshold 80 % at boot and after resume (POWER-3/5); a “Low battery” then “Battery critical” notification while discharging (POWER-6); idle 2 min screens off → 5 min hyprlock → 15 min lock + suspend; Super+L and the control center Lock button show the same hyprlock; before every suspend the session locks first; application idle inhibitors pause the timeline; lid close with no external display → lock + suspend, with an external display → stay awake on the external output with the internal panel off; short power-button press → lock + suspend (IDLE-1…12). Modes, timeouts, lid and power button actions and the charge limit are set in Settings → Power (D-342, D-343); the charge limit switches a Dell battery to the Custom charging mode of the BIOS.

### 2. Verify and run the checks

```bash
bash common/scripts/verify-power.sh          # automated (63 checks)
bash common/scripts/verify-idle.sh           # automated (92 checks)
bash common/scripts/power-checks.sh evidence # automated evidence section
bash common/scripts/idle-checks.sh evidence  # automated evidence section
bash common/scripts/power-checks.sh power    # guided: POWER-1…6
bash common/scripts/idle-checks.sh           # guided: lock idle lid sleep
```

The guided `power` section temporarily raises the warning thresholds while discharging (restored on exit). The guided `idle` section starts a `systemd-inhibit --what=idle` stand-in (released on exit) for the IDLE-11 test; the timeline waits are 2/5/15 minutes. When testing a wrong password at the lock screen, remember `pam_faillock` (3 failures → 10-minute timeout shared with sudo/login) and reset with `sudo faillock --user $USER --reset` if needed. Reports: `docs/reports/<date>-verify-{power,idle}.txt`, `docs/reports/<date>-{power,idle}-checks-*.txt`.

Phase 9 is closed — verified on the Dell Latitude 5300 on 2026-12-30 (`power-checks.sh power` **7 PASS / 0 FAIL / 0 SKIP**, idle guided checks lock 5/0/0 + IDLE-11 resume PASS + lid/sleep/timeline PASS; outcome in [docs/how/09-power-idle.md](how/09-power-idle.md#guided-runs-device-2026-12-30), reports in `docs/reports/2026-12-30-*.txt`).

## Phase 10 — Default applications (Google Chrome)

```bash
bash common/scripts/apps.sh   # or: bash install.sh (runs this in Phase 10)
```

`apps.sh` installs the default-app package lists — `common/dependencies/apps.txt` with `pacman -Syu --needed` (no repo packages today; the other decided apps are listed by their own components) and `common/dependencies/apps-aur.txt` (`google-chrome`) with `yay -S --needed` — after the yay bootstrap above, then asserts every package is installed. It is idempotent. Chrome follows the dark/light theme through the stowed `chrome-flags.conf` (D-187) and resolves as the `google-chrome` dock pin (D-146). Verify with:

```bash
bash common/scripts/verify-apps.sh
```

Reports: `docs/reports/<date>-apps.txt`, `docs/reports/<date>-verify-apps.txt` (D-38, D-76, D-299).

## Phase 12 — Files (Quickshell file manager)

```bash
bash common/scripts/files.sh   # or: bash install.sh (Phases 1–12)
```

`files.sh` installs `common/dependencies/files.txt` (`fd`, `ffmpegthumbnailer`,
`zip`, `unzip`, `7zip`, `gvfs`, `gvfs-mtp`, `python-gobject` and the existing
`udisks2`/`udiskie`/`ripgrep`/`libarchive`/`poppler`/`wl-clipboard`/`jq`/`file`),
stows `files`, `quickshell` and `hypr`, creates
`~/.local/share/files/scripts/` for Scripts actions, seeds the `files*` keys in
`settings.json` and `files-state.json`, registers `files.desktop` as the default
handler for `inode/directory`/`inode/mount-point`, enables the
`files-dbus.service` user unit (`org.freedesktop.FileManager1`), and removes
Dolphin, Konsole and the KDE/Qt theming packages plus their stale generated
files (D-248, FILES-64). Restart the shell/Hyprland (`hyprctl reload`) after it
runs.

`Super+E`, `xdg-open ~`, the dock `files` pin and browser "Show in folder"
(`FileManager1`) all open/focus the Files window (`files-open.sh`); the window
is a standalone `qs -p ~/.config/quickshell/shell/files.qml` process, so nothing
runs while it is closed. It opens floating; Files settings → Window mode switches
it to tiling (D-303). Run the automated checks inside the session:

```bash
bash common/scripts/verify-files.sh
bash common/scripts/files-checks.sh
```

Reports: `docs/reports/<date>-files.txt`, `docs/reports/<date>-verify-files.txt`,
`docs/reports/<date>-files-checks*.txt`.

## After Phase 9

Phases 10–11 are documented in the roadmap and their scripts land as each phase is implemented. Their order, scope and acceptance criteria are in [roadmap.md](roadmap.md):

| Phase | What it adds |
| --- | --- |
| 2 — [Hardware enablement](how/02-hardware.md) | Device drivers, firmware, microcode, suspend and Fn keys on the Dell |
| 3 — [System services](how/03-system-services.md) | NetworkManager, BlueZ, PipeWire/WirePlumber, polkit, portals |
| 4 — [Hyprland session](how/04-hyprland.md) | Hyprland Lua config, monitors, input, decorations, keybinds, screenshots |
| 5 — [Greeter & login](how/05-greeter.md) | greetd + Quickshell greeter |
| 6 — [Shell core](how/06-shell-core.md) | Quickshell bar, launcher, notifications, OSD, overview, cheatsheet, media, clipboard |
| 7 — [Control center](how/07-control-center.md) | Wi-Fi/Bluetooth/display/audio menus, wallpaper/theme, OCR/recording, settings |
| 8 — [Dock](how/08-dock.md) | Bottom auto-hiding dock with pinned + running apps |
| 9 — [Power, idle & lock](how/09-power-idle.md) | Charge threshold service, low-battery warning, hypridle, hyprlock, lid rule |
| 10 — [Packaging](how/10-packaging.md) | Reproducible packaging of everything above (in progress: AUR helper yay installed from the AUR by the setup, not vendored — D-177; default apps component installs Google Chrome from the AUR — D-299) |
| 12 — [Files](how/12-files.md) | Quickshell-native file manager replacing Dolphin; removes the KDE/Qt theming stack (D-247…D-291) |

## Where to look next

- Something failed? Each phase has a HOW note with the reasoning and the commands — start with [`docs/how/01-base-install.md`](how/01-base-install.md) for Phase 1.
- Want to know *why* a choice was made? Every requirement has a decision ID — see [decisions.md](what/decisions.md).
- Using a different machine? Read [`docs/hardware/README.md`](hardware/README.md) and add its folder before installing.

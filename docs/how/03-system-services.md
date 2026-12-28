# 03 — System services

**Roadmap phase:** [Phase 3](../roadmap.md#phase-3--system-services)
**Status:** done — verified on the Dell Latitude 5300 (2026-12-28): `verify-system-services.sh` 22/22 PASS, `services-checks.sh` 13/13 PASS; reports in `docs/reports/` (details below). Follow-ups carried forward: `hyprpolkitagent` and `udiskie` start with the Hyprland session (Phase 4, D-83/D-86); portals used from the session (Phase 4, D-84); gnome-keyring PAM unlock (Phase 5, D-88).

This note records the Phase 3 implementation approach: which packages and services bring up networking, Bluetooth, audio, polkit, portals, secrets and removable media after Phase 2, before any shell exists.

## Files

| File | Role |
| --- | --- |
| [`common/dependencies/system-services.txt`](../../common/dependencies/system-services.txt) | Common service package list (D-08, D-74, D-77, D-83…D-90) |
| [`common/scripts/system-services.sh`](../../common/scripts/system-services.sh) | Installs the packages, enables NetworkManager, BlueZ, udisks2 and systemd-timesyncd at boot, unblocks Bluetooth rfkill, runs the device audio-mixer quirk, enables the PipeWire/WirePlumber user units — idempotent, sudo only for system steps |
| [`common/scripts/verify-system-services.sh`](../../common/scripts/verify-system-services.sh) | Automated Phase 3 acceptance checks: packages, units, connection, Bluetooth adapter + rfkill, PipeWire devices, scripted audio routing test (D-89); lists the interactive checks |
| [`common/scripts/services-checks.sh`](../../common/scripts/services-checks.sh) | Interactive checks: Wi-Fi overview, Bluetooth pairing/connect/disconnect via `bluetoothctl` (D-90), rfkill soft-block/unblock, headphone plug/unplug hotplug (AUD-3) |
| [`hardware/dell-latitude-5300/scripts/audio-mixer.sh`](../../hardware/dell-latitude-5300/scripts/audio-mixer.sh) | Device overlay: applies Master 100 % + Auto-Mute Mode Disabled and persists them with `alsactl store` (D-61, D-87) |
| [`hardware/dell-latitude-5300/scripts/verify-hardware.sh`](../../hardware/dell-latitude-5300/scripts/verify-hardware.sh) | Phase 2 checks plus the ALC3254 Auto-Mute Mode check (D-61/D-87) |
| [`docs/reports/`](../reports/README.md) | Dated reports written by the Phase 3 scripts when run from a checkout |
| [`install.sh`](../../install.sh) | Entry point — on the installed system runs Phase 2 then Phase 3 (`system-services.sh`) |
| [`verify.sh`](../../verify.sh) | Entry point — runs Phase 1, Phase 2 (device overlay) and Phase 3 checks |

## Decisions (D-83…D-91)

| Decision | Choice |
| --- | --- |
| D-83 Polkit agent | `hyprpolkitagent` — official Hyprland project agent; installed now, started with the Hyprland session in Phase 4 |
| D-84 Portals | `xdg-desktop-portal` + `xdg-desktop-portal-hyprland` (official) + `xdg-desktop-portal-gtk` (conventional fallback); used once the session sets `XDG_CURRENT_DESKTOP` in Phase 4 |
| D-85 Audio packages | `pipewire` + `pipewire-audio` (audio codec support — not a meta package) + `pipewire-alsa` (ALSA `pipewire` PCM) + `pipewire-pulse` (PulseAudio replacement, pulls `libpulse` with `pactl`) + `wireplumber`; no JACK/32-bit client libraries in v1 (amended after the 2026-12-28 run) |
| D-86 Removable media | `udisks2` service enabled now + `udiskie` (conventional minimal-WM automount helper) started as a systemd user service with the session in Phase 4; shell notification with the shell (D-77) |
| D-87 Audio mixer quirk | Persisted in the device overlay (`audio-mixer.sh`: `amixer` + `alsactl store`, restored by `alsa-restore.service`), not in the common core (D-02, D-15) |
| D-88 Keyring PAM unlock | Phase 3 installs `gnome-keyring` + `libsecret`; `pam_gnome_keyring` is configured with the greetd PAM stack in Phase 5 (D-74) |
| D-89 Audio verification | Units + PipeWire device checks, then a scripted routing test through the `pipewire` ALSA device (`speaker-test` tone + `arecord` microphone peak); hardware already verified in Phase 2 |
| D-90 Bluetooth verification | `bluez` + `bluez-utils` (`bluetoothctl`) + `libldac`; adapter/rfkill automated, pairing/connect/disconnect via `bluetoothctl` in `services-checks.sh` |
| D-91 Layout | `common/dependencies/system-services.txt` + `common/scripts/{system-services,verify-system-services,services-checks}.sh`; wired into `install.sh` and `verify.sh`; common reports in `docs/reports/` |

## Packages

`common/dependencies/system-services.txt`:

| Area | Packages | Notes |
| --- | --- | --- |
| Networking | `networkmanager` | Already installed by Phase 1; listed so the component is self-contained. Keeps the default `wpa_supplicant` backend (D-08). No `nm-applet` (NET-2) |
| Bluetooth | `bluez`, `bluez-utils`, `libldac` | `bluetoothctl` comes from `bluez-utils`; `libldac` enables LDAC for Bluetooth headphones (D-90) |
| Audio | `pipewire`, `pipewire-audio`, `pipewire-alsa`, `pipewire-pulse`, `wireplumber`, `alsa-utils` | `pipewire-audio` is audio codec support, not a meta package — `pipewire-alsa` (the ALSA `pipewire` PCM used by the D-89 routing test) and `pipewire-pulse` (PulseAudio replacement, pulls `libpulse` with `pactl`) are separate packages; `alsa-utils` is runtime: `alsa-restore.service` restores the ALC3254 mixer state at boot (D-87), and `amixer`/`alsactl` apply it during setup; it also provides `speaker-test`/`arecord` (D-89) |
| Polkit / portals | `polkit`, `hyprpolkitagent`, `xdg-desktop-portal`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk` | D-83, D-84. Note: `xdg-desktop-portal-hyprland` may pull `hyprland` early — harmless, its configuration lands in Phase 4 |
| Secrets | `gnome-keyring`, `libsecret` | D-74, D-88; PAM unlock in Phase 5 |
| Removable media | `udisks2`, `udiskie` | D-77, D-86 |

## Services

| Service | Scope | Phase 3 action |
| --- | --- | --- |
| `NetworkManager.service` | system | enabled at boot (already from Phase 1), connected before verification |
| `bluetooth.service` | system | enabled at boot; rfkill soft-block cleared |
| `udisks2.service` | system | enabled at boot |
| `systemd-timesyncd.service` | system | enabled at boot, NTP synchronized (D-45) |
| `pipewire.socket`, `pipewire-pulse.socket`, `wireplumber.service` | user | enabled for the invoking user with `systemctl --user` |
| `hyprpolkitagent` | user session | started by the Hyprland session in Phase 4 (D-83) |
| `udiskie.service` | user session | enabled/started with the Hyprland session in Phase 4 (D-86) |
| `xdg-desktop-portal*` | user (D-Bus) | used from the Hyprland session in Phase 4 (D-84) |
| `pam_gnome_keyring` | PAM | configured with greetd in Phase 5 (D-88) |
| `alsa-restore.service` | system | enabled by `audio-mixer.sh` to restore the stored ALC3254 state (D-87) |

## Procedure (on the installed system)

From the repo checkout, as your normal user, connected to the network:

1. Run the installer entry point (Phase 2 is idempotent, then Phase 3 runs) or the Phase 3 script directly:

   ```bash
   bash install.sh                          # Phase 2 then Phase 3
   # or: bash common/scripts/system-services.sh
   ```

2. The script installs `common/dependencies/system-services.txt`, enables the system services, applies the Dell audio-mixer quirk when the device overlay provides it, and enables the PipeWire/WirePlumber user units for your user. It writes `docs/reports/<date>-system-services.txt`.

3. Run the automated checks:

   ```bash
   bash verify.sh                           # Phase 1, Phase 2 and Phase 3
   # or: bash common/scripts/verify-system-services.sh
   ```

   `verify-system-services.sh` prints PASS/FAIL per criterion and writes `docs/reports/<date>-verify-system-services.txt`. Its audio routing test plays a 1-second tone and records 3 seconds from the microphone — make a sound during the recording.

4. Run the interactive checks:

   ```bash
   bash common/scripts/services-checks.sh
   ```

   It walks through the Wi-Fi overview, Bluetooth pairing/connect/disconnect with `bluetoothctl` (put the device in pairing mode; the script scans and asks for the MAC address), the Bluetooth rfkill soft-block/unblock toggle, and the headphone plug/unplug hotplug check. Output is saved to `docs/reports/<date>-services-checks.txt`.

5. Commit the reports, update the roadmap status and the WHAT notes, and record any findings here.

## Verification (Phase 3 exit criteria)

| Criterion | How it is verified |
| --- | --- |
| NET-1 NetworkManager manages networking; wired + Wi-Fi working (`nmtui`/`nmcli`) | `verify-system-services.sh`: package + unit active/enabled, `nmcli` state `connected`, Wi-Fi device managed; `services-checks.sh` shows active connections and stored Wi-Fi profiles |
| NET-3 Wi-Fi secrets stay with NetworkManager | `services-checks.sh` lists `802-11-wireless` profiles stored by NetworkManager; nothing in the repo |
| BLUE-1 BlueZ enabled; adapter visible; pairing verified | `verify-system-services.sh`: package, `bluetooth.service` active/enabled, `bluetoothctl list` controller, rfkill unblocked; `services-checks.sh`: scan, pair, connect, disconnect, rfkill toggle |
| AUD-1 PipeWire + WirePlumber only audio server; ALSA clients pass through | `verify-system-services.sh`: packages, user units active/enabled, `pactl` ALSA sink + source, `wpctl status`, `speaker-test`/`arecord` through the `pipewire` ALSA device |
| AUD-3 hotplug updates devices without restarting anything | `services-checks.sh`: plug/unplug headphones, compare the PipeWire sink/port state before and after |
| Services enabled at boot | `verify-system-services.sh` checks `is-active` and `is-enabled` for the system units and user units |

## Outcome

**Run 1 — 2026-12-28** (reports committed in `docs/reports/2026-12-28-*.txt`):

- Package install, system units (NetworkManager, Bluetooth, udisks2, timesyncd all active + enabled), NetworkManager connected (`Haven 5`), Bluetooth adapter visible + rfkill unblocked, secrets/polkit/portals/removable packages: **PASS**.
- Device audio-mixer quirk (`audio-mixer.sh`): **PASS** — Master 100 % unmuted, Auto-Mute Mode Disabled, `/var/lib/alsa/asound.state` stored, `alsa-restore.service` enabled.
- Phase 2 `verify-hardware.sh`: 24 PASS, 0 FAIL (incl. the new Auto-Mute check).
- **FAIL (7) — cause found and fixed:** `system-services.sh` stopped at `Unit pipewire-pulse.socket does not exist`. `pipewire-audio` is not a meta package on Arch — `pipewire-alsa` and `pipewire-pulse` are separate split packages, so without `pipewire-pulse` there is no pulse socket, no `pactl` (`libpulse`), and no ALSA `pipewire` PCM; every PipeWire unit/device/routing check failed and `services-checks.sh` exited on the missing `pactl`. Fixed by adding `pipewire-alsa` and `pipewire-pulse` to `system-services.txt` (D-85 amended).
- **Next:** re-run `bash common/scripts/system-services.sh`, then `bash verify.sh` and `bash common/scripts/services-checks.sh` on the Dell (new dated reports overwrite today's), and close the phase when all pass.

**Run 2 — 2026-12-28** (same report files, overwritten and committed in `77546a6`):

- `system-services.sh`: 20 packages (incl. `pipewire-alsa`, `pipewire-pulse`), 4 system units active + enabled, mixer quirk PASS, PipeWire/WirePlumber user units enabled and active (V1: the split-package fix worked).
- `verify-system-services.sh`: **22 PASS, 0 FAIL** — services, NetworkManager connected (`Haven 5`, Wi-Fi profile stored), NTP synced, Bluetooth adapter + rfkill, PipeWire sink/source/`wpctl`, playback + microphone routing test through the `pipewire` ALSA device (peak 32768 = 0.0 dBFS), secrets/polkit/portals/removable packages.
- `services-checks.sh`: **12 PASS, 1 FAIL** — Wi-Fi overview, Bluetooth scan/pair (OnePlus 11R 5G)/connect/usable/disconnect, rfkill soft-block/unblock + `hci0` back, headphone plug/unplug hotplug (AUD-3) all PASS. The one FAIL was the optional *remove test pairing* step (`bluetoothctl remove` failed after disconnect, error swallowed). Not a Phase 3 criterion (BLUE-1 covers pair/connect/disconnect); the step now captures the BlueZ error, retries once after disconnect settles and records a NOTE instead of a FAIL — re-run `services-checks.sh` to confirm, then close the phase.
- `verify-hardware.sh` (Phase 2): 24 PASS, 0 FAIL.

**Run 3 — 2026-12-28** (report committed in `e1cfc10`): re-ran `services-checks.sh` after the test-pairing removal fix — **13 PASS, 0 FAIL, 0 skipped**. The pairing was removed cleanly (`[PASS] Removed 2C:A7:EF:EE:B7:EC from paired devices`).

**Phase 3 is done.**

- NET-1/3: NetworkManager enabled at boot, Wi-Fi connected (`Haven 5`), profile stored by NetworkManager (no secrets in the repo).
- BLUE-1: BlueZ enabled, adapter `hci0` visible and unblocked, pair/connect/usable/disconnect (OnePlus 11R 5G), `rfkill` soft-block/unblock.
- AUD-1/3: PipeWire + WirePlumber user units active + enabled, ALSA sink and microphone source, tone and microphone capture through the `pipewire` ALSA device, headphone plug/unplug hotplug updates the port without restarting anything.
- Services enabled at boot: NetworkManager, Bluetooth, udisks2, systemd-timesyncd (system); `pipewire.socket`, `pipewire-pulse.socket`, `wireplumber.service` (user).
- Device audio-mixer quirk applied and persisted (`audio-mixer.sh`, D-87); Phase 2 `verify-hardware.sh` 24/24 PASS with the Auto-Mute check.
- Reports: `docs/reports/2026-12-28-{system-services,verify-system-services,services-checks}.txt`.

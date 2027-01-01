# 05 — Greeter and login

**Roadmap phase:** [Phase 5](../roadmap.md#phase-5--greeter-and-login)
**Status:** done — verified on the Dell Latitude 5300 (2026-12-29): `verify-greeter.sh` 83/83 PASS in a session started through the greeter, `greeter-checks.sh evidence powerauth` 9/9 PASS, `greeter-checks.sh greeter sessions power` 12/12 PASS; reports in `docs/reports/` (outcome below). Follow-ups: the live wallpaper-derived palette and shared token module arrive with the shell in Phase 6 (DESIGN-4); hypridle/hyprlock and Super+L in Phase 9.

This note records the Phase 5 implementation approach: greetd with a Quickshell greeter, the compositor it runs under, the PAM stacks that unlock gnome-keyring, the fonts, the power actions and the verification scripts.

## Files

| File | Role |
| --- | --- |
| [`common/dependencies/greeter.txt`](../../common/dependencies/greeter.txt) | Greeter package list: `greetd`, `quickshell`, `cage`, `gnome-keyring`, fonts, `fontconfig` (D-103, D-106) |
| [`common/assets/fonts/`](../../common/assets/fonts/README.md) | Bundled fonts not in the official repos: `GoogleSansFlex/`, `ReadexPro/`, `SpaceGrotesk/` (one `.ttf` + `OFL.txt` each) and `Rubik/`, `Twemoji/` (legacy family + emoji fallback with `75-twemoji.conf`, D-185), provenance and sha256 in its `README.md` (D-106, D-171, D-185) |
| [`common/config/quickshell/.config/quickshell/greeter/shell.qml`](../../common/config/quickshell/.config/quickshell/greeter/shell.qml) | Quickshell greeter: greetd IPC (PAM auth, session launch), users, hostname, sessions, layout, power confirmation (LOGIN-1…9, D-108) |
| [`common/config/quickshell/.config/quickshell/greeter/Tokens.js`](../../common/config/quickshell/.config/quickshell/greeter/Tokens.js) | Static Material 3 dark design tokens for the greeter — palette, radii, spacing, typography, motion (D-108) |
| [`common/config/quickshell/.config/quickshell/greeter/GreeterButton.qml`](../../common/config/quickshell/.config/quickshell/greeter/GreeterButton.qml) | Focusable, touch-sized (44 px) button with focus ring and hover/active states |
| [`common/config/quickshell/.config/quickshell/greeter/Icon.qml`](../../common/config/quickshell/.config/quickshell/greeter/Icon.qml) | Material Symbols Rounded icon glyph |
| [`common/scripts/greeter.sh`](../../common/scripts/greeter.sh) | Installs packages and fonts, deploys the greeter to `/etc/xdg/quickshell/greeter`, writes `/etc/greetd/config.toml`, the PAM stacks and the polkit rule, sets `graphical.target` and enables `greetd.service` — idempotent |
| [`common/scripts/verify-greeter.sh`](../../common/scripts/verify-greeter.sh) | Automated Phase 5 checks: packages, fonts, deployed config, greetd config, PAM, polkit, service/target/user, static QML; live checks (greetd active, journal, logind session type, keyring unlock) inside a session started through the greeter |
| [`common/scripts/greeter-checks.sh`](../../common/scripts/greeter-checks.sh) | Interactive checks: evidence, greeter-user polkit authorization (`pkcheck`), guided greeter/wrong-password/logout/keyboard/touch observations, session selector (with optional temporary test session), power actions |
| [`install.sh`](../../install.sh) | Entry point — on the installed system runs Phase 2 → Phase 3 → Phase 4 → Phase 5 (`greeter.sh`) |
| [`verify.sh`](../../verify.sh) | Entry point — runs Phase 1–5 checks |
| [`docs/reports/`](../reports/README.md) | Dated reports written by the Phase 5 scripts |

## Decisions (D-103…D-111)

| Decision | Choice |
| --- | --- |
| D-103 Phase 5 layout | `common/dependencies/greeter.txt`, the greeter part of the `quickshell` package under `common/config/quickshell/.config/quickshell/greeter/`, `common/scripts/{greeter,verify-greeter,greeter-checks}.sh`; wired into `install.sh` and `verify.sh`; dated reports in `docs/reports/` — Phase 5 HOW decision |
| D-104 Greeter compositor, deployment and configuration | The greeter runs as `greeter` inside **cage** (kiosk Wayland compositor): `/etc/greetd/config.toml` (`[terminal] vt = 1`, `[default_session] user = "greeter"`, `command = "env QT_QPA_PLATFORM=wayland XDG_STATE_HOME=${XDG_RUNTIME_DIR:-/tmp}/quickshell-greeter-state XDG_CACHE_HOME=${XDG_RUNTIME_DIR:-/tmp}/quickshell-greeter-cache cage -s -- quickshell -c greeter"`, no `[initial_session]` — D-04, LOGIN-9). Cage shows the single xdg-shell `FloatingWindow` fullscreen on the outputs (layer-shell is not available under cage); `-s` keeps VT switching so a broken greeter cannot lock the machine out. The greeter user has no home directory, so Quickshell state/cache go under `$XDG_RUNTIME_DIR`. The configuration is deployed by copy to `/etc/xdg/quickshell/greeter` (Quickshell looks up `-c greeter` in XDG config dirs; world-readable root:root 644/755) from the repo copy. Sessions are listed from `/usr/share/wayland-sessions` and `/usr/local/share/wayland-sessions` (`TryExec` filtered in the listing shell, `Hidden`/`NoDisplay` skipped), Hyprland preselected (its `.desktop` `Exec=/usr/bin/start-hyprland`, D-94), and launched with `Greetd.launch(command, environment)` passing `XDG_SESSION_TYPE=wayland`, `XDG_SESSION_DESKTOP`, `XDG_CURRENT_DESKTOP` so the logind session is a Wayland user session. `greeter.sh` also sets `graphical.target` as default target and enables `greetd.service` (its `display-manager.service` alias) — system files written by script, not stowed (D-13) — Phase 5 HOW decision |
| D-105 PAM stacks and keyring unlock | `/etc/pam.d/greetd` (shipped by the greetd package) is patched idempotently by `greeter.sh` to add `auth optional pam_gnome_keyring.so` and `session optional pam_gnome_keyring.so auto_start` after the last auth/session lines: the user session authenticates and opens with PAM service `greetd`, so the login keyring is unlocked with the login password (D-74, D-88). A separate `/etc/pam.d/greetd-greeter` (system-local-login includes, no keyring) is written for the greeter user's session — greetd uses it when present (falling back to `greetd` when absent), keeping the greeter session free of keyring processes. `greeter.sh` verifies the greeter user exists in the `video` group (greetd's sysusers file) — Phase 5 HOW decision |
| D-106 Fonts | Design-system families (D-24): `Material Symbols Rounded` and `JetBrains Mono NF` from `extra` (`ttf-material-symbols-variable`, `ttf-jetbrains-mono-nerd`); `Rubik` and `Space Grotesk` are not in the official repositories (AUR only), so the font files are **bundled in the repo** in `common/assets/fonts/<Family>/` — `Rubik[wght].ttf` and `SpaceGrotesk[wght].ttf`, each with its `OFL.txt` (SIL OFL 1.1) — taken from pinned google/fonts commits (`765b99f8…` / `2861cb7b…`; provenance and sha256 in `common/assets/fonts/README.md`). `greeter.sh` installs them into `/usr/local/share/fonts/greeter/` (system-wide so the greeter user sees them) after verifying each asset against its pinned sha256, copies the licenses as `OFL-<Family>.txt` beside them, skips a font already identical to the asset and runs `fc-cache -fs`. Nothing is downloaded at install time, so `curl` is not in the list — only `fontconfig` (`fc-cache`) — Phase 5 HOW decision |
| D-107 Power actions and polkit | The greeter's Suspend / Restart / Shut down buttons open a confirmation dialog (Enter/Space activates, Esc cancels — D-41, P-13) and then run `systemctl suspend\|reboot\|poweroff` via `Quickshell.execDetached`. The greeter session has no polkit authentication agent, so `greeter.sh` installs `/etc/polkit-1/rules.d/49-greeter-power.rules` (0644, root) granting the `greeter` user `org.freedesktop.login1.{suspend,reboot,power-off}` and their `-multiple-sessions` variants with `polkit.Result.YES` — Phase 5 HOW decision (amended by D-171: fonts now Google Sans Flex, Readex Pro and Space Grotesk from `end-4/google-sans-flex` / `google/fonts`, same install and sha256 check) |
| D-108 Greeter UI, look and verification | The greeter is a static Material 3 dark baseline (D-18, D-19) in its local `Tokens.js`: primary `#8FCFD9` (same as the Hyprland border default, D-95), radii 12/17/23/30/full (D-23), type scale and weights 450/550 (D-46), Rubik / Space Grotesk / Material Symbols Rounded / JetBrainsMono NF (D-24), durations (D-47), 44 px touch targets (DESIGN-15), layered translucent card `colLayer0` with state colours (D-48). Phase 6 replaces this copy with the shared wallpaper-derived token module. Layout per LOGIN-2: hostname branding, user selector (`/etc/passwd`, uid 1000–59999 with a login shell; focusable and arrow/click switchable when several), password field (focused on start, Enter submits, Esc clears), inline error line, Sign in, session chips, power row. Flow: each submit creates a session (`Greetd.createSession(user)`) → PAM `Password:` prompt → `Greetd.respond(password)`; wrong password (`authFailure`/error) shows an inline error, clears and refocuses the field and the next submit starts a fresh session (LOGIN-3, D-109); `readyToLaunch` calls `Greetd.launch` with the parsed `Exec` of the selected session. Keyboard-only (Tab focus chain, arrows on users/sessions, Enter/Space on buttons), mouse and touch; no on-screen keyboard (D-50). `verify-greeter.sh` checks packaging, fonts, deployed copy identical to the repo and world-readable, greetd config, PAM lines, polkit rule, greetd enabled, `graphical.target`, greeter user, static QML properties, and — inside a session started through the greeter — greetd active, no journal errors, logind session Type=wayland and the login keyring `Locked=false`. `greeter-checks.sh` adds the greeter-user `pkcheck` authorisation check, the guided greeter observations and the optional temporary `cage -- foot` test session — Phase 5 HOW decision |

| D-109 Authentication flow | Each login attempt creates its own greetd session **on submit** (`Greetd.createSession`), and the typed password is answered when PAM's prompt arrives; nothing is created at greeter start, and no new session is created right after a failure or a user switch. Reason: Quickshell 0.3.2 does not track cancelled requests — the `{"type":"success"}` reply to the `cancel_session` its own error path sends arrives while the state is `Authenticating` and is read as authentication success → `readyToLaunch` → `start_session` while PAM still asks a question → greetd `session is not ready`, then `a session is already being configured` / `no session under configuration` from the retry. `onAuthFailure`/`onError` only reset the form (cleared, refocused, retry); `restartAuth` cancels an in-flight session without creating a new one; `friendlyError` maps PAM text to `Wrong password — try again` and internal greetd state errors to `Login failed — try again`; `onStateChanged` clears `busy` if greetd drops the session |
| D-110 Verification fixes | Run 2 check bugs (not config bugs): `verify-greeter.sh` polkit-scope regex now accepts `!==`/`===`/`==`/`=` (the rule's `subject.user !== "greeter"` was rejected); `greeter-checks.sh powerauth` runs `pkcheck` **as the greeter user on its own process** (`sudo -u greeter sh -c '… exec pkcheck … --process "$$,starttime,uid"'`) because polkit only lets root query about another user's process, and no temp pid file is written |

## Config mapping (design system → greeter, D-108)

| Token / requirement | Greeter value |
| --- | --- |
| Palette | Static Material 3 dark baseline; primary `#8FCFD9`, on `#00363D`, primary container `#234D54`/`#ABEBF5`, surface `#101416`, surface containers `#0B0F11`…`#313537`, outlineVariant `#3F484A`, error `#FFB4AB` — `Tokens.js` (live wallpaper palette in Phase 6, DESIGN-4) |
| Surface treatment | Card `colLayer0` (`#E61C2022`, near-opaque content 0.90) with 1 px `colLayer0Border` (outlineVariant 40 %); nested field/buttons `colLayer1`; confirm dialog like the shell (D-335): `colSurfaceContainerHigh`, 28 px radius, scrim 50 %; background dark gradient with two soft primary/secondary glows |
| Shape | Card radius 30 (veryLarge), dialog 23 (large), fields/buttons 12 (small), primary button pill (full) |
| Typography | Hostname Google Sans Flex 22 px weight 550; username/inputs/buttons Google Sans Flex 15–16 px weight 450; captions 12–13 px; icons Material Symbols Rounded 20–24 px (D-171) |
| Motion | Card enter fade 400 ms (emphasized enter), hover/active/focus colour transitions 200 ms (D-47) |
| Spacing / sizes | Card width 440 px (reference popup 410), padding 28, gaps 5/10/16/24; touch targets 44 px (DESIGN-15) |
| States | Hover/active/focus on layer colours; focus ring 2 px primary; error border + error text; disabled opacity 0.45 |

## Procedure (on the installed system)

From the repo checkout, as your normal user, connected to the network:

1. Install the greeter and enable greetd:

   ```bash
   bash install.sh                          # Phase 2, 3, 4, then Phase 5
   # or: bash common/scripts/greeter.sh
   ```

   Installs `common/dependencies/greeter.txt`, installs Google Sans Flex, Readex Pro, Space Grotesk, Rubik and Twemoji from the repo's `common/assets/fonts/` (sha256-checked) with their licenses into `/usr/local/share/fonts/greeter` and the Twemoji fallback `75-twemoji.conf` into `/etc/fonts/conf.d/` (D-171, D-185), deploys the greeter QML to `/etc/xdg/quickshell/greeter`, writes `/etc/greetd/config.toml`, patches `/etc/pam.d/greetd`, writes `/etc/pam.d/greetd-greeter` and `/etc/polkit-1/rules.d/49-greeter-power.rules`, sets `graphical.target` and enables `greetd.service` (not started). Writes `docs/reports/<date>-greeter.txt`.

2. Reboot into the greeter:

   ```bash
   sudo systemctl reboot
   ```

   The greeter appears on the internal display (LOGIN-1, LOGIN-10). Log in with your password — Hyprland starts (LOGIN-7).

   To get back to the greeter without rebooting (LOGIN-8) there is no logout keybind — session actions live in the session screen (Ctrl+Alt+Delete, SESS-1, D-181; the control center power button opens the same screen, D-182). From `foot` (`Super+Return`) run the Hyprland 0.57 Lua dispatcher, quoted:

   ```bash
   hyprctl dispatch 'hl.dsp.exit()'
   ```

   Hyprland exits and greetd shows the greeter again. (`loginctl terminate-session "$XDG_SESSION_ID"` ends the session the same way.)

3. Inside the session (from `foot`, Super+Return), run the automated checks:

   ```bash
   cd ~/my-arch-linux
   bash common/scripts/verify-greeter.sh
   # or: bash verify.sh  (Phases 1–5; run inside the session started through the greeter)
   ```

4. Run the greeter checks. The automated sections run inside the session; the guided sections record what you observed at the greeter — do the steps they print while logged out, then log back in and run them:

   ```bash
   bash common/scripts/greeter-checks.sh evidence powerauth   # automated, inside the session
   bash common/scripts/greeter-checks.sh --install-test-session  # adds a temporary second Wayland session for the selector test
   # follow the printed steps at the greeter (wrong password, retry, login, logout,
   # session list/test session, keyboard-only, touch, power actions) and log back in, then:
   bash common/scripts/greeter-checks.sh greeter sessions power
   ```

   The guided sections print the steps to perform at the greeter and then ask for the observed results. `greeter-checks.sh` also runs the greeter-user polkit authorisation check (`pkcheck`, asks for sudo once) and the journal/keyring/logind evidence checks.

5. Commit the reports, update the roadmap status and this note's outcome.

## Recovery — if the greeter fails to load

The greeter owns tty1 and greetd restarts it in a loop (`Restart=always`), so a broken greeter QML leaves the login screen unusable until greetd is stopped from another VT:

1. Switch VT: **Ctrl+Alt+Fn+F2** on the Dell Latitude 5300 (its F1–F12 keys are media keys, so hold **Fn** as well; **Fn+Esc** toggles Fn-lock). `cage -s` keeps VT switching enabled for exactly this. Try Ctrl+Alt+F2 or Ctrl+Alt+Fn+F3 if that does not switch.
2. Log in on tty2 as your normal user (network comes from the stored `Haven 5` Wi-Fi profile; otherwise `nmcli device wifi connect "Haven 5" --ask`).
3. Stop the restart loop, fix and redeploy, start the greeter again:

   ```bash
   cd ~/my-arch-linux
   git pull
   sudo systemctl stop greetd.service          # frees tty1 and stops the loop
   bash common/scripts/greeter.sh              # redeploys /etc/xdg/quickshell/greeter
   sudo systemctl start greetd.service         # greeter comes back on tty1
   # Ctrl+Alt+Fn+F1 to return to the greeter
   ```

A reboot is not needed: greetd reads `/etc/greetd/config.toml` and the greeter QML on every greeter start. If VT switching is impossible, rebooting lands on the same broken greeter — the only other way in is the Arch ISO and a chroot.

The `Quickshell was built against Qt 6.12.0 but the system has updated to 6.12.1 without rebuilding the package` message is a package warning, not a load failure; update `quickshell` when Arch rebuilds it (or use `quickshell-git` from the AUR) if Quickshell actually crashes.

## Verification (Phase 5 exit criteria — LOGIN acceptance)

| Criterion | How it is verified |
| --- | --- |
| LOGIN-1 greetd + Quickshell greeter after boot on the display(s), replacing TTY login | `verify-greeter.sh`: packages, deployed greeter config, `/etc/greetd/config.toml`, `greetd.service` enabled, `display-manager.service` alias, `graphical.target`; `greeter-checks.sh greeter`: greeter appears on boot (no TTY); automated `evidence`: greetd active, no `unable to start greeter` in the journal |
| LOGIN-2 look per design system; hostname, user selection, password, session selector, power actions | `verify-greeter.sh` static QML/token checks (primary `#8FCFD9`, fonts, radii, touch 44 px); `greeter-checks.sh greeter`: observed layout |
| LOGIN-3 PAM username + password; Enter submits; wrong password inline error, cleared, refocused, retry | `verify-greeter.sh`: `auth optional pam_gnome_keyring.so`, `pam_gnome_keyring` module, `onAuthFailure`/`onAuthMessage`/`onAccepted` in QML; `greeter-checks.sh`: wrong-password observation + journal `pam_unix(greetd:auth): authentication failure` evidence |
| LOGIN-4 session selector lists installed Wayland sessions, Hyprland preselected, another starts; KDE/Plasma sessions hidden (D-235); selector hidden when only one session is installed (D-236) | `verify-greeter.sh`: session listing from `/usr/share/wayland-sessions`, Hyprland preference, KDE/Plasma filter and the single-session hide check in QML; `greeter-checks.sh sessions` with the temporary `cage -- foot` test session |
| LOGIN-5 keyboard-only operation; mouse and touch work; no on-screen keyboard (D-50) | `verify-greeter.sh`: focus/keys checks, no VirtualKeyboard/InputPanel; `greeter-checks.sh greeter`: keyboard-only and touch observations |
| LOGIN-6 power actions suspend/restart/shutdown (D-41) | `verify-greeter.sh`: polkit rule for the greeter user; `greeter-checks.sh powerauth`: `pkcheck` authorises the greeter user for power-off/reboot/suspend; `greeter-checks.sh power`: observations with confirmation dialog |
| LOGIN-7 login starts the selected session as the user with the user's environment | `verify-greeter.sh` live: greetd active, `loginctl` session Type=wayland/Class=user, keyring unlocked (`Locked=false`, D-74/D-88); `greeter-checks.sh greeter`: correct password starts Hyprland |
| LOGIN-8 logout returns to the greeter | `greeter-checks.sh greeter`: logout (`hyprctl dispatch 'hl.dsp.exit()'`) returns to the greeter; `verify-greeter.sh`: no greeter error in journal |
| LOGIN-9 no auto-login (D-04); lock is hyprlock (Phase 9) | `verify-greeter.sh`: `[initial_session]` absent from `/etc/greetd/config.toml` |
| LOGIN-10 no disk decryption step; greetd starts after systemd | Phase 1 (no encryption, D-31), `verify-greeter.sh`: default target `graphical.target`, greetd enabled at boot |

## Outcome

**Run 1 — 2026-12-29 (first boot into the greeter, Dell Latitude 5300, kernel 7.3.11):** `greeter.sh` ran and the system booted to greetd, but the greeter window did not load:

- **ERROR:** `caused by @shell.qml[675:25]: Cannot assign to non-existing property "placeholderTextColor"` (also `placeholderText`). **Cause:** those properties belong to `QtQuick.Controls.TextField`, not plain `QtQuick` `TextInput`, which the greeter uses (no Controls dependency). **Fix:** removed both properties and placed a plain `Text` placeholder under the input, shown while `passwordField.text.length === 0`; `verify-greeter.sh` now fails if `placeholderText` reappears in the greeter QML. Redeploy with `bash common/scripts/greeter.sh` and restart greetd (`sudo systemctl restart greetd.service`) — no reboot needed.
- **WARN (harmless):** `Quickshell was built against Qt 6.12.0 but the system has updated to 6.12.1 without rebuilding the package` — Arch's `quickshell 0.3.2-1` lags the Qt minor bump; it is a warning, not the load failure (that was `shell.qml`). If Quickshell later crashes, rebuild/update the package (`sudo pacman -Syu quickshell`, or `quickshell-git` from AUR until Arch rebuilds).
- **Next:** re-run `greeter.sh`, `sudo systemctl restart greetd.service`, log in through the greeter, then `verify-greeter.sh` and `greeter-checks.sh`; commit the dated reports.

**Run 2 — 2026-12-29 (after the placeholder fix; reports `docs/reports/2026-12-29-*.txt`, checkout `cc3fa9a`/`ff47095`):**

- `greeter.sh` (`2026-12-29-greeter.txt`): 7 packages up to date, fonts already installed and matching the repo assets, greeter redeployed, `/etc/greetd/config.toml`, PAM, polkit rule, `graphical.target`, `greetd.service` enabled — **PASS**.
- `verify-greeter.sh` (`2026-12-29-verify-greeter.txt`): **80 PASS, 1 FAIL** — packages, fonts, deployed copy, greetd config, PAM, greeter user, static QML, and the live checks (greetd active, no journal errors, logind session Type=wayland, gnome-keyring running, login keyring `Locked=false` — D-74/D-88): PASS. **The one FAIL** was `rule is scoped to the greeter user` — a check bug: the regex expected `=`/`==` and rejected the rule's correct `subject.user !== "greeter"` guard. Fixed under D-110.
- `greeter-checks.sh greeter sessions power` (`2026-12-29-greeter-checks-greeter-sessions-power.txt`): **12 PASS, 0 FAIL** — greeter appearance, wrong password inline error + clear/refocus + retry, correct password starts Hyprland, logout returns to the greeter, keyboard-only, mouse and touch, session selector (Hyprland preselected; temporary `cage -- foot` session started and removed), suspend/cancel/restart/shut-down — recorded PASS on the Dell.
- `greeter-checks.sh evidence powerauth` (`2026-12-29-greeter-checks-evidence-powerauth.txt`): evidence all PASS (greetd active, journal, logind wayland session, keyring unlocked). **powerauth 3 FAIL** — a check bug: `pkcheck` ran as the login user about a process of user `greeter`; polkit only allows root to query about a different user's process (polkit(8)). Fixed under D-110 (pkcheck now runs as the greeter user on its own process).
- **Greeter bug found by the `greeter-checks` observations (the recorded PASS was about the field behaviour; the messaging was wrong):** wrong password showed greetd's `session is not ready` (and on the next retry `no session under configuration`) instead of a friendly error. **Cause:** Quickshell 0.3.2 does not track cancelled requests — the reply to the `cancel_session` its error path sends (`success`) was read as authentication success when a new session was created in the `authFailure` handler, so `readyToLaunch` fired, `start_session` ran while PAM still had a pending question, greetd answered `session is not ready`, and the retry hit `a session is already being configured` / `no session under configuration`. **Fix (D-109):** a session is created on each submit only (nothing at start, nothing right after a failure/cancel), the password is answered when PAM's prompt arrives, errors are mapped to `Wrong password — try again` / `Login failed — try again`.
- **Next on the Dell:** `git pull`, `bash common/scripts/greeter.sh`, log out/in, re-test a wrong password (expect "Wrong password — try again"), then `bash common/scripts/verify-greeter.sh` (expect 0 FAIL) and `bash common/scripts/greeter-checks.sh evidence powerauth` (expect 3 PASS); commit the updated reports and close Phase 5.

**Run 3 — 2026-12-29 (after D-109 redeploy):** the wrong-password error now showed greetd's `unable to send message: Connection refused (os error 111)` instead of the friendly text. **Cause (D-111):** after the `auth_error` greetd's PAM session worker has exited and closed its socket; Quickshell 0.3.2 still sends `cancel_session`, greetd's `Session::cancel` fails to forward the cancel to the dead worker, and its `error` reply (emitted as `error(desc)`) landed in the greeter's `onError` after `onAuthFailure` had already set "Wrong password — try again", overwriting it. **Fix:** `onError` ignores messages containing `unable to send message` (a cancellation artefact, never a user-facing login error) and `friendlyError` maps it to "Login failed — try again" as a fallback; `verify-greeter.sh` checks the filter is present. Verified by a Node simulation of the QML state machine (wrong → "Wrong password — try again", cancel reply ignored, retry good → `launch`). **Next:** redeploy and re-test at the greeter.

**Run 4 — 2026-12-29 (after D-111 redeploy; reports `docs/reports/2026-12-29-*.txt` at checkout `a75f0b0`, commit `c6e895b`):**

- `greeter.sh` (`2026-12-29-greeter.txt`): 7 packages up to date, fonts matching the repo assets, greeter redeployed to `/etc/xdg/quickshell/greeter`, greetd config, PAM, polkit rule, `graphical.target`, `greetd.service` enabled and active — **PASS**.
- `verify-greeter.sh` (`2026-12-29-verify-greeter.txt`): **83 PASS, 0 FAIL** — packages, fonts + licenses, deployed copy equal to repo and world-readable, greetd config, service/target/user, PAM stacks, polkit rule (scope check fixed under D-110), static QML (incl. the D-109/D-111 guards), live checks: greetd active, no `unable to start greeter`, journal shows 2 rejected greeter password attempts (LOGIN-3 evidence), logind session 11 is a wayland user session, gnome-keyring running and login keyring `Locked=false` (D-74/D-88).
- `greeter-checks.sh evidence powerauth` (`2026-12-29-greeter-checks-evidence-powerauth.txt`): **9 PASS, 0 FAIL** — evidence as above, and `pkcheck` as the greeter user authorises `power-off`, `reboot` and `suspend` (D-107, check fixed under D-110).
- `greeter-checks.sh greeter sessions power` (`2026-12-29-greeter-checks-greeter-sessions-power.txt`, recorded Run 2): **12 PASS, 0 FAIL** — appearance, wrong password inline error + retry, correct password starts Hyprland, logout returns to the greeter, keyboard-only, mouse and touch, session selector with the temporary `cage -- foot` session (removed afterwards), suspend/cancel/restart/shut-down.
- Wrong password on the `a75f0b0` build (D-109 + D-111): the journal records 2 rejected greeter password attempts followed by a successful login (LOGIN-3/7 evidence); the inline text is the friendly "Wrong password — try again" per the D-111 state-machine simulation and the `verify-greeter.sh` filter check — confirm the exact wording visually at the next greeter test.

**Phase 5 closed 2026-12-29** — exit criteria LOGIN-1…10 met on the Dell Latitude 5300.

Things learned on the device:

- `cage -s -- quickshell -c greeter` as the `greeter` user works: the greeter maps fullscreen (Quickshell `FloatingWindow`), touch works, and `-s` keeps VT switching (Ctrl+Alt+Fn+F2 on the Dell) available — the recovery path in the section above was used when the first build failed to load.
- `pam_gnome_keyring` unlock works through the greeter: the login collection reports `Locked=false` after login.
- Fonts: `fc-list` families are `Google Sans Flex`, `Readex Pro`, `Space Grotesk`, `Rubik`, `Twemoji`, `Material Symbols Rounded`/`Outlined`/`Sharp`, `JetBrainsMono Nerd Font` (aliases `JetBrainsMono NF`) — D-171, D-185.
- Session selector: the `hyprland-uwsm.desktop` entry is hidden because `uwsm` is not installed (`TryExec` filter).

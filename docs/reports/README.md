# Common phase verification reports

Raw output from the common-core scripts run on the installed laptop (see [docs/how/](../how/README.md)). Each script writes a dated report here when run from a repo checkout, so the run can be committed and reviewed. Device-specific reports stay under [`docs/hardware/<device>/reports/`](../hardware/dell-latitude-5300/reports/README.md).

| File pattern | Script | Contents |
| --- | --- | --- |
| `<date>-system-services.txt` | `common/scripts/system-services.sh` | Service package install, enabled system/user units, device audio-mixer quirk result |
| `<date>-verify-system-services.txt` | `common/scripts/verify-system-services.sh` | Automated PASS/FAIL checks (services, NetworkManager, Bluetooth, PipeWire, audio routing test) and the remaining interactive checks |
| `<date>-services-checks.txt` | `common/scripts/services-checks.sh` | Interactive check results (Wi-Fi overview, Bluetooth pairing/connect/disconnect, rfkill toggle, headphone hotplug) |
| `<date>-hyprland.txt` | `common/scripts/hyprland.sh` | Session package install, stow links, screenshot directory, gsettings appearance, udiskie user unit |
| `<date>-verify-hyprland.txt` | `common/scripts/verify-hyprland.sh` | Automated PASS/FAIL checks (packages, stow symlinks, tools, static config, appearance; live session checks when run inside Hyprland) and the remaining interactive checks |
| `<date>-hyprland-checks.txt` | `common/scripts/hyprland-checks.sh` | Interactive check results (tiling/floating, keybinds, monitor hotplug, screenshot keybinds, polkit/portal dialogs, USB auto-mount, touch/touchpad, hardware keys) |
| `<date>-greeter.txt` | `common/scripts/greeter.sh` | Greeter package/font install, deployed greeter config, `/etc/greetd/config.toml`, PAM stacks, polkit rule, default target and greetd unit |
| `<date>-verify-greeter.txt` | `common/scripts/verify-greeter.sh` | Automated PASS/FAIL checks (packages, fonts, deployed greeter config, greetd config, PAM, polkit, service/target/user, static QML; live checks when run in a session started through the greeter) and the remaining interactive checks |
| `<date>-greeter-checks.txt` | `common/scripts/greeter-checks.sh` | Evidence, greeter-user polkit authorisation, and interactive/guided greeter check results (appearance, wrong password, login, logout, session selector, power actions, keyboard and touch) |
| `<date>-shell.txt` | `common/scripts/shell.sh` | Shell package install, UPower/power-profiles-daemon services, stow links for `quickshell` + `hypr`, state directory |
| `<date>-verify-shell.txt` | `common/scripts/verify-shell.sh` | Automated PASS/FAIL checks (packages, tools, services, stow symlinks, shared tokens/widgets, static QML/config properties for every shell surface; live session checks when the shell runs) and the remaining interactive checks |
| `<date>-shell-checks.txt` (and `<date>-shell-checks-<sections>.txt` for partial runs) | `common/scripts/shell-checks.sh` | Evidence and interactive check results (bar, launcher, notifications, OSD, overview, cheatsheet, media, clipboard, fullscreen) |

| `<date>-qml-lint.txt` | `common/scripts/qml-lint.sh` | QML lint results (built-in checks and qmllint over the Quickshell shell and greeter); generated on standalone runs, skipped by the pre-commit hook (`NO_REPORT=1`) and by `verify.sh` |

Notes:

- Running a script twice on the same day overwrites that day's report.
- `NO_REPORT=1` skips writing a report; `REPORT_DIR=<dir>` writes it somewhere else.
- Reports are generated evidence, not a replacement for updating the roadmap and the HOW note when a phase closes.

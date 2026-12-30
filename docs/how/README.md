# HOW

Implementation notes — exact commands, package choices, file layouts, gotchas — written **when a roadmap phase starts**, alongside the scripts it describes (scripts and configs live at the repo root in `common/` and `hardware/`).

## Planned files

| File | Roadmap phase |
| --- | --- |
| `01-base-install.md` | Phase 1 — Arch base install (archinstall config JSON + steps, D-54) |
| `02-hardware.md` | Phase 2 — Hardware enablement (Dell Latitude 5300) |
| `03-system-services.md` | Phase 3 — System services |
| `04-hyprland.md` | Phase 4 — Hyprland session |
| `05-greeter.md` | Phase 5 — Greeter & login |
| `06-shell-core.md` | Phase 6 — Quickshell shell core |
| `07-control-center.md` | Phase 7 — Control center & menus |
| `08-dock.md` | Phase 8 — Dock |
| `09-power-idle.md` | Phase 9 — Power, idle & lock |
| `10-packaging.md` | Phase 10 — Packaging & reproducibility |

Status: [`01-base-install.md`](01-base-install.md) done (Phase 1 — installed and verified); [`02-hardware.md`](02-hardware.md) done (Phase 2 — verified on the fresh install, reports committed); [`03-system-services.md`](03-system-services.md) done (Phase 3 — verified on the Dell, reports committed); [`04-hyprland.md`](04-hyprland.md) done (Phase 4 — verified on the Dell, reports committed); [`05-greeter.md`](05-greeter.md) done (Phase 5 — verified on the Dell, reports committed); [`06-shell-core.md`](06-shell-core.md) done (Phase 6 — verified on the Dell 2026-12-29: `verify-shell.sh` 214/0, `verify-greeter.sh` 89/0, full `shell-checks.sh` 52/0/0 with MEDIA-1…4 deferred per D-124 — no MPRIS player installed yet; reports committed; top bar rebuilt to the dots-hyprland bar 2026-12-30, D-170, `verify-shell.sh` 245/0; dots-hyprland fonts matched and bundled in the repo 2026-12-30, D-171); [`07-control-center.md`](07-control-center.md) done (Phase 7 — verified on the Dell 2026-12-29: `verify-control-center.sh` 249/0, interactive sections PASS, reports committed); [`08-dock.md`](08-dock.md) done (Phase 8 — verified on the Dell 2026-12-29: `verify-dock.sh` 138/0, `dock-checks.sh evidence` 8/8, guided `dock-checks.sh dock` 7/0/0 after D-153; outside-click menu dismissal D-155, slide/menuItem fix D-156, dots-hyprland-style rework D-157; reports committed); [`09-power-idle.md`](09-power-idle.md) done (Phase 9 — verified on the Dell 2026-12-29/30: `verify-power.sh` 71/0, `verify-idle.sh` 95/0, `power-checks.sh power` 7/0/0, idle guided checks PASS including lid/sleep/power button/timeline; D-165…D-167 fixed control-center Lock/Suspend, lock-screen touch and battery-warning dismissal; reports committed); [`10-packaging.md`](10-packaging.md) in progress (Phase 10 — AUR helper bootstrap yay installed from the AUR by the setup, not packaged with the repo, and installed first on the installed system, D-177 supersedes D-169, `verify-yay.sh` 14/0 on the Dell 2026-12-30; reports committed).

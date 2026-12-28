# my-arch-linux

Documentation, scripts and dependency manifests for a reproducible **Arch Linux + Hyprland + Quickshell** setup on a laptop, structured to grow to more machines later.

The project has two layers:

- **Common** — everything that applies to any machine: base install, desktop session, Quickshell shell, keybinds, apps, stow config packages, scripts and dependency lists.
- **Hardware-specific** — one folder per device under `hardware/`, holding device facts, driver/package deltas, quirks and config overrides. Current device: **Dell Latitude 5300 (touchscreen)**.

## Approach

- **WHAT first** — [docs/what/](docs/what/README.md) defines what the system will consist of, with stable requirement IDs. It is machine-independent; machine-specific facts live in `hardware/<device>/`.
- **HOW later** — [docs/roadmap.md](docs/roadmap.md) is the phased build order from the Arch ISO to a finished desktop. Exact commands, package choices and scripts are written when a phase starts, together with a `docs/how/` note.

> Status: **Phase 0 done — the WHAT is fully decided** (spec, design system, decisions D-01…D-58, no open items). **Phase 1 in progress** — the archinstall config and wrapper are written ([`common/archinstall/config.json`](common/archinstall/config.json), [`common/scripts/base.sh`](common/scripts/base.sh), [HOW](docs/how/01-base-install.md)); next is running it on the laptop from the Arch ISO.

## Repository layout

| Path | Contents |
| --- | --- |
| `docs/what/` | The WHAT specification — one document per subsystem, the [design system](docs/what/design-system.md) + [decisions.md](docs/what/decisions.md) |
| `docs/reference/` | External projects used strictly as reference (inspiration only) — e.g. [dots-hyprland](docs/reference/dots-hyprland.md) |
| `docs/roadmap.md` | Phased plan: Arch install → drivers → desktop → shell → packaging |
| `docs/how/` | Implementation notes, added per roadmap phase alongside the scripts |
| `common/` | Universal deployables: `archinstall/` (Phase 1 config JSON), `config/` (stow packages), `dependencies/`, `scripts/` — added per phase |
| `hardware/README.md` | How device folders work and how to add a new device |
| `hardware/dell-latitude-5300/` | Device folder for the current laptop (inventory, requirements, overlay) |

## Conventions

- Requirement IDs (`BAR-3`, `POWER-2`, `DESIGN-4`, …) are stable; roadmap phases and acceptance checks refer to them.
- Common docs and scripts never mention a specific machine; device behaviour lives in `hardware/<device>/`.
- **Reference ≠ decision:** external projects (e.g. dots-hyprland) are recorded in `docs/reference/` for inspiration only; nothing is adopted until it is an explicit decision in [decisions.md](docs/what/decisions.md). Adopted visual values go into [design-system.md](docs/what/design-system.md).
- All visual surfaces follow the design system — one token vocabulary for colour, shape, type, spacing, motion and elevation.
- Scripts are stored non-executable and run as `bash <script>.sh` (no `chmod +x`).
- Configs are deployed with GNU stow: packages under `config/<package>/` mirror `$HOME` and are linked in, never copied.
- All docs are living documents: when a decision is made, [decisions.md](docs/what/decisions.md) and the relevant WHAT document are updated.

## Getting started

1. Read [docs/what/README.md](docs/what/README.md) for the full picture and [docs/what/design-system.md](docs/what/design-system.md) for the visual rules.
2. Read the decisions in [docs/what/decisions.md](docs/what/decisions.md) — all are closed.
3. Follow [docs/roadmap.md](docs/roadmap.md) phase by phase.

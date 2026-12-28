# my-arch-linux

Documentation, scripts and dependency manifests for a reproducible **Arch Linux + Hyprland + Quickshell** setup on a laptop, structured to grow to more machines later.

The repo has two halves, and two layers:

- **`docs/`** — prose only: the WHAT spec, HOW notes, the roadmap and per-device facts. Nothing here is applied to a machine.
- **`deploy/`** — output only: everything that gets stowed, installed or run. See [`deploy/README.md`](deploy/README.md).

Both halves split into a **common** layer (everything that applies to any machine: base install, desktop session, Quickshell shell, keybinds, apps, stow config packages, scripts and dependency lists) and a **hardware-specific** layer (one folder per device, holding device facts, driver/package deltas, quirks and config overrides). Current device: **Dell Latitude 5300 (touchscreen)**.

## Approach

- **WHAT first** — [docs/what/](docs/what/README.md) defines what the system will consist of, with stable requirement IDs. It is machine-independent; machine-specific facts live in `docs/hardware/<device>/`, device deployables in `deploy/hardware/<device>/`.
- **HOW later** — [docs/roadmap.md](docs/roadmap.md) is the phased build order from the Arch ISO to a finished desktop. Exact commands, package choices and scripts are written when a phase starts, together with a `docs/how/` note.

> Status: **Phase 0 done — the WHAT is fully decided** (spec, design system, decisions D-01…D-58, no open items). **Phase 1 in progress** — the archinstall config and wrapper are written ([`deploy/common/archinstall/config.json`](deploy/common/archinstall/config.json), [`deploy/common/scripts/base.sh`](deploy/common/scripts/base.sh), [HOW](docs/how/01-base-install.md)); next is running it on the laptop from the Arch ISO.

## Repository layout

| Path | Contents |
| --- | --- |
| `docs/what/` | The WHAT specification — one document per subsystem, the [design system](docs/what/design-system.md) + [decisions.md](docs/what/decisions.md) |
| `docs/reference/` | External projects used strictly as reference (inspiration only) — e.g. [dots-hyprland](docs/reference/dots-hyprland.md) |
| `docs/roadmap.md` | Phased plan: Arch install → drivers → desktop → shell → packaging |
| `docs/how/` | Implementation notes, added per roadmap phase alongside the scripts |
| `docs/hardware/` | Per-device documentation — identity, requirements, [inventory](docs/hardware/dell-latitude-5300/inventory.md) ([how device folders work](docs/hardware/README.md)) |
| `deploy/` | Everything applied to a machine — see [`deploy/README.md`](deploy/README.md) |
| `deploy/common/` | The common layer: `archinstall/` (Phase 1 config JSON), `config/` (stow packages), `dependencies/`, `scripts/` |
| `deploy/hardware/<device>/` | The device overlay: only what a device needs beyond common |

## Conventions

- Requirement IDs (`BAR-3`, `POWER-2`, `DESIGN-4`, …) are stable; roadmap phases and acceptance checks refer to them.
- Prose lives in `docs/`, deployables in `deploy/` — no scripts or configs in `docs/`, no prose in `deploy/` (only its index README).
- Common docs and scripts never mention a specific machine; device behaviour lives in `docs/hardware/<device>/` and `deploy/hardware/<device>/`.
- **Reference ≠ decision:** external projects (e.g. dots-hyprland) are recorded in `docs/reference/` for inspiration only; nothing is adopted until it is an explicit decision in [decisions.md](docs/what/decisions.md). Adopted visual values go into [design-system.md](docs/what/design-system.md).
- All visual surfaces follow the design system — one token vocabulary for colour, shape, type, spacing, motion and elevation.
- Scripts are stored non-executable and run as `bash <script>.sh` (no `chmod +x`).
- Configs are deployed with GNU stow: packages under `config/<package>/` mirror `$HOME` and are linked in, never copied.
- All docs are living documents: when a decision is made, [decisions.md](docs/what/decisions.md) and the relevant WHAT document are updated.

## Getting started

1. Read [docs/what/README.md](docs/what/README.md) for the full picture and [docs/what/design-system.md](docs/what/design-system.md) for the visual rules.
2. Read the decisions in [docs/what/decisions.md](docs/what/decisions.md) — all are closed.
3. Follow [docs/roadmap.md](docs/roadmap.md) phase by phase.

# Deployment and repository conventions

**Status:** decided (D-13); layout updated for the `docs/` + `deploy/` split
**Applies to:** whole repo (common layer; device overlays follow the same rules)

## Layers

- **`deploy/common/`** — what every machine gets: stow config packages, scripts, dependency lists.
- **`deploy/hardware/<device>/`** — per-machine overlay applied after the base: extra dependencies, scripts and stow packages for that device only.

Setting up a machine = base Arch (Phase 1) → common items in roadmap order → device overlay items in roadmap order.

## Planned repository layout

```text
my-arch-linux/
├── docs/                       # prose only — never applied to a machine
│   ├── what/                  # WHAT spec (this directory)
│   ├── how/                   # HOW notes, one per phase, written with the scripts
│   ├── hardware/<device>/     # device README.md + inventory.md
│   └── roadmap.md             # build order
└── deploy/                    # output only — stowed, installed or run
    ├── README.md              # map of this tree
    ├── common/
    │   ├── archinstall/config.json # archinstall config for the Phase 1 base install
    │   ├── config/<package>/  # GNU stow packages, mirroring $HOME paths
    │   ├── dependencies/<component>.txt
    │   └── scripts/<component>.sh
    └── hardware/
        └── <device>/
            ├── config/  dependencies/  scripts/   # only real device deltas
```

## Configs — GNU stow (D-13)

Paths in this and the next two sections are relative to `deploy/common/`; a device overlay uses the same layout under `deploy/hardware/<device>/`.

- A stow package is a directory whose contents mirror `$HOME` (e.g. `config/quickshell/.config/quickshell/...`).
- Linked with `stow`; files in `$HOME` are symlinks, never copies.
- Packages are named after the component they configure: `hypr`, `quickshell`, `foot`, `hyprlock`, …
- **System configuration** (files under `/etc`, systemd units in `/etc/systemd/system`) cannot be stowed; the matching script writes it.
- Device overlay packages (`deploy/hardware/<device>/config/`) are applied after the common ones; any conflict is explicit and documented in the device `README.md`.

## Scripts

- One script per component, at `scripts/<component>.sh`; device-specific scripts in `deploy/hardware/<device>/scripts/`.
- **Stored non-executable (mode 644)** and always run as `bash <script>.sh` — never `chmod +x`.
- Rules: `set -euo pipefail`; idempotent (re-running is safe); states what it will do and checks prerequisites; user-level steps need no root, system-level steps use `sudo`; no secrets; fail loudly with a clear message.
- Order of execution is defined by [roadmap.md](../roadmap.md); each script stays individually runnable.
- The prose conventions live here in `docs/`; `deploy/` itself only carries [`deploy/README.md`](../../deploy/README.md) as a map of the tree.

## Dependencies

- One list per component: `dependencies/<component>.txt` — official-repo packages, one pacman package name per line, `#` comments allowed.
- AUR packages, if ever needed: `dependencies/<component>.aur.txt`.
- Each list starts with a comment naming the WHAT requirement(s) it serves; installed with `pacman -S --needed - < <component>.txt`.
- Component names follow the WHAT/roadmap: `base`, `system-services`, `hyprland`, `greeter`, `shell`, `power`, `idle`, …

## Definition of deployed (per component)

1. WHAT requirements exist and are referenced from the roadmap phase.
2. Dependency list present; every package justified.
3. Script(s) present, idempotent, tested on a fresh system.
4. Stow package(s) present and linked (if the component has user config).
5. Acceptance criteria from the WHAT doc pass.
6. Docs updated: decision register, `docs/how/`, roadmap status.

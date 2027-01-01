# Deployment and repository conventions

**Status:** decided (D-13); layout updated for the root payload + `docs/` split
**Applies to:** whole repo (common layer; device overlays follow the same rules)

## Layers

- **`common/`** — what every machine gets: stow config packages, scripts, dependency lists.
- **`hardware/<device>/`** — per-machine overlay applied after the base: extra dependencies, scripts and stow packages for that device only.

Setting up a machine = base Arch (Phase 1) → common items in roadmap order → device overlay items in roadmap order. The entry point is `install.sh` at the repo root.

## Planned repository layout

```text
my-arch-linux/
├── README.md                   # end-user front door: install, layout, documentation
├── install.sh                  # entry point — runs the phase scripts in roadmap order
├── verify.sh                   # entry point — checks an installed machine against the roadmap requirements
├── common/                     # what every machine gets
│   ├── archinstall/config.json # archinstall config for the Phase 1 base install
│   ├── assets/                 # bundled files copied onto the machine (fonts, later wallpapers)
│   ├── config/<package>/      # GNU stow packages, mirroring $HOME paths
│   ├── dependencies/<component>.txt
│   ├── system/                       # root-owned files a script installs (e.g. the charge limit helper)
│   └── scripts/<component>.sh
├── hardware/
│   └── <device>/              # device overlay — only real device deltas
│       ├── config/  dependencies/  scripts/
└── docs/                       # everything about the project — never applied to a machine
    ├── install.md             # end-user install guide
    ├── what/                  # WHAT spec (this directory)
    ├── how/                   # HOW notes, one per phase, written with the scripts
    ├── hardware/<device>/     # device README.md + inventory.md
    └── roadmap.md             # build order
```

## Configs — GNU stow (D-13)

Paths in this and the next two sections are relative to `common/`; a device overlay uses the same layout under `hardware/<device>/`.

- A stow package is a directory whose contents mirror `$HOME` (e.g. `config/quickshell/.config/quickshell/...`).
- Linked with `stow`; files in `$HOME` are symlinks, never copies.
- Packages are named after the component they configure: `hypr`, `quickshell`, `foot`, `hyprlock`, …
- **System configuration** (files under `/etc`, systemd units in `/etc/systemd/system`) cannot be stowed; the matching script writes it.
- Device overlay packages (`hardware/<device>/config/`) are applied after the common ones; any conflict is explicit and documented in the device `README.md`.

## Assets

Files that ship in the repo and are copied onto the machine (they cannot be stowed because they live outside `$HOME` or are binary) go under `assets/` in the component layer — `common/assets/<kind>/` (a device overlay uses `hardware/<device>/assets/`). Each asset folder carries a `README.md` with its origin (pinned commit / URL), license file and checksum where applicable; the component script installs the files with `sudo install` and checks their sha256; the matching verification script compares the installed file with the repo copy. Current: `common/assets/fonts/` (Google Sans Flex, Readex Pro, Space Grotesk — D-106, D-171).

## Scripts

- One script per component, at `scripts/<component>.sh`; device-specific scripts in `hardware/<device>/scripts/`.
- **Stored non-executable (mode 644)** and always run as `bash <script>.sh` — never `chmod +x`.
- Rules: `set -euo pipefail`; idempotent (re-running is safe); states what it will do and checks prerequisites; user-level steps need no root, system-level steps use `sudo`; no secrets; fail loudly with a clear message.
- Order of execution is defined by [roadmap.md](../roadmap.md); each script stays individually runnable. The root `install.sh` runs the phases in that order.
- Project documentation lives in `docs/` (spec, how notes, roadmap, device facts, install guide); the repo root and `common/`/`hardware/` contain only what is applied to a machine.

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

# deploy

Everything in this tree is applied to a machine — stowed, installed or run. Documentation lives in [`docs/`](../docs/what/README.md); this folder holds no prose beyond this map.

Conventions (stow, scripts, dependency lists) are defined in [docs/what/deployment.md](../docs/what/deployment.md). Order of execution is defined by [docs/roadmap.md](../docs/roadmap.md).

## Layers

A machine gets the **common** layer first, then its **device overlay**:

```text
deploy/
├── common/                        what every machine gets
│   ├── archinstall/config.json    archinstall config for the Phase 1 base install
│   ├── config/<package>/          GNU stow packages, mirroring $HOME
│   ├── dependencies/<component>.txt
│   └── scripts/<component>.sh
└── hardware/<device>/             only what that device needs, applied after common
    ├── config/
    ├── dependencies/
    └── scripts/
```

| Folder | Contents |
| --- | --- |
| `common/archinstall/` | archinstall config JSON (Phase 1) — disk layout and credentials are filled in by `scripts/base.sh` |
| `common/config/` | GNU stow packages linked into `$HOME` (symlinks, never copies); system files under `/etc` are written by a script, not stowed |
| `common/dependencies/` | Package lists — one pacman package per line, `#` comments allowed, installed with `pacman -S --needed - < <component>.txt` |
| `common/scripts/` | One script per component — stored non-executable (644), run as `bash <script>.sh`, idempotent |
| `hardware/<device>/` | Device overlay: the same three folders, only for real device deltas; facts and requirements live in [`docs/hardware/<device>/`](../docs/hardware/README.md) |

## Status

`common/archinstall/config.json` and `common/scripts/base.sh` written (Phase 1); `hardware/dell-latitude-5300/dependencies/hardware.txt` drafted (Phase 2). Everything else is added per roadmap phase.

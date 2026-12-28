# common

Everything here applies to **every** machine. Device-only additions live in [`hardware/<device>/`](../hardware/README.md) and are applied after this layer.

Conventions are defined in [docs/what/deployment.md](../docs/what/deployment.md).

| Folder | Contents |
| --- | --- |
| [`archinstall/`](archinstall/config.json) | archinstall config JSON for the Phase 1 base install (disk layout and credentials are filled in by the wrapper) |
| [`config/`](config/README.md) | GNU stow packages (dotfiles) linked into `$HOME` |
| [`dependencies/`](dependencies/README.md) | Per-component package lists |
| [`scripts/`](scripts/README.md) | Per-component setup scripts |

Status: Phase 1 written — [`archinstall/config.json`](archinstall/config.json) and [`scripts/base.sh`](scripts/base.sh) (see [docs/how/01-base-install.md](../docs/how/01-base-install.md)); the rest is added per roadmap phase.

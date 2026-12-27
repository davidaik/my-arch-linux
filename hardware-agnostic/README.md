# hardware-agnostic

Everything here applies to **every** machine. Device-only additions live in [`hardware/<device>/`](../hardware/README.md) and are applied after this layer.

Conventions are defined in [docs/what/deployment.md](../docs/what/deployment.md).

| Folder | Contents |
| --- | --- |
| [`config/`](config/README.md) | GNU stow packages (dotfiles) linked into `$HOME` |
| [`dependencies/`](dependencies/README.md) | Per-component package lists |
| [`scripts/`](scripts/README.md) | Per-component setup scripts |

Status: scaffolding only — content is added per roadmap phase; nothing implemented yet.

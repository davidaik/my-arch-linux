# scripts — per-component setup scripts

One script per component, e.g. `base.sh`, `system-services.sh`, `hyprland.sh`, `greeter.sh`, `shell.sh`, `power.sh`, `idle.sh` (exact names chosen when written).

Conventions (see [docs/what/deployment.md](../../docs/what/deployment.md)):

- Stored **non-executable** (mode 644) and always run as `bash <script>.sh`.
- `set -euo pipefail`; idempotent; states what it does; checks prerequisites; no secrets.
- User-level and system-level steps are clearly separated; system steps use `sudo`.
- Execution order is defined by the roadmap; each script stays individually runnable.

Status: `base.sh` written (Phase 1, [docs/how/01-base-install.md](../../docs/how/01-base-install.md)); the remaining scripts are written per roadmap phase.

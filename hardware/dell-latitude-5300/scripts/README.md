# scripts — Dell Latitude 5300

Device-specific setup scripts, same conventions as [`hardware-agnostic/scripts/`](../../../hardware-agnostic/scripts/README.md): non-executable (644), run with `bash script.sh`, idempotent, clear output.

Planned candidates (from the device requirements):

- `inventory.sh` — automate the checks in [inventory.md](../inventory.md) and print/record the results
- charge-threshold setup (if `/sys/class/power_supply/<BAT>/charge_control_end_threshold` exists)
- any audio quirk needed (recorded in [README.md](../README.md))

Status: empty — planned for Phase 2 / Phase 9.

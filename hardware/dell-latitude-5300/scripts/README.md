# scripts — Dell Latitude 5300

Device-specific setup scripts, same conventions as [`hardware-agnostic/scripts/`](../../../hardware-agnostic/scripts/README.md): non-executable (644), run with `bash script.sh`, idempotent, clear output.

Planned candidates (from the device requirements):

- `inventory.sh` — automate the checks in [inventory.md](../inventory.md) and print/record the results
- charge-threshold setup (`BAT0` supports `charge_control_end_threshold`; end = 80 only, D-64 — service owned by Phase 9 / POWER-3)
- no audio quirk expected (kernel-default HDA, D-61); add one only if Phase 2 verification fails

Status: empty — planned for Phase 2 / Phase 9.

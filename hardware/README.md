# Hardware-specific folders

One folder per machine: `hardware/<vendor>-<model>/` (lowercase, kebab-case). Current devices:

| Folder | Device | Notes |
| --- | --- | --- |
| [`dell-latitude-5300/`](dell-latitude-5300/README.md) | Dell Latitude 5300 (touchscreen) | first/current machine |

## Layering model

A machine gets the **hardware-agnostic** base (`hardware-agnostic/` + `docs/what/`) plus its **device overlay** (`hardware/<device>/`). The overlay is applied after the base and contains only what is specific to that machine.

## What lives in a device folder

| Item | Purpose |
| --- | --- |
| `README.md` | Device identity, hardware-specific requirements (`HW-<DEVICE>-n`), quirks, points of attention |
| `inventory.md` | Verified hardware facts collected from the actual machine, with the checks used |
| `dependencies/` | Package lists only this device needs (same format as the hardware-agnostic lists) |
| `scripts/` | Setup scripts only this device needs (same conventions: non-executable, `bash script.sh`, idempotent) |
| `config/` | GNU stow packages with device-specific config/overrides, applied after the hardware-agnostic packages |

Only create `dependencies/`, `scripts/` or `config/` content when the device actually needs it; empty placeholder READMEs explain the intended contents.

## Rules

- Hardware-agnostic docs and scripts never mention a specific machine.
- Device facts are recorded only after they are verified on the machine (`inventory.md`), with the status updated in the device `README.md`.
- Device-specific requirement IDs use the `HW-<DEVICE>-n` pattern, e.g. `HW-DELL5300-1`.
- Device overlays must not silently override hardware-agnostic behaviour: a conflict is documented in the device `README.md`.

## Adding a new device

1. Create `hardware/<vendor>-<model>/` with `README.md` and `inventory.md` (copy the Latitude 5300 folder as a template).
2. Run the inventory checks on the machine and fill `inventory.md`.
3. Write the device requirements from what the inventory shows (microcode, GPU, Wi-Fi/BT, audio, touch, battery, backlight, panels, suspend).
4. Add `dependencies/`, `scripts/`, `config/` only for real device deltas.
5. Add the device to the table above.

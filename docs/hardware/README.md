# Hardware-specific documentation

Prose for each machine: `docs/hardware/<vendor>-<model>/` (lowercase, kebab-case). Current devices:

| Folder | Device | Notes |
| --- | --- | --- |
| [`dell-latitude-5300/`](dell-latitude-5300/README.md) | Dell Latitude 5300 (touchscreen) | first/current machine |

Deployables for a device (stow packages, package lists, scripts) live separately in [`deploy/hardware/<device>/`](../../deploy/README.md).

## Layering model

A machine gets the **common** base (`docs/what/` + `deploy/common/`) plus its **device overlay** (`docs/hardware/<device>/` + `deploy/hardware/<device>/`). The overlay is applied after the base and contains only what is specific to that machine.

## What lives in a device's docs folder

| Item | Purpose |
| --- | --- |
| `README.md` | Device identity, hardware-specific requirements (`HW-<DEVICE>-n`), quirks, points of attention |
| `inventory.md` | Verified hardware facts collected from the actual machine, with the checks used |

## What lives in its deploy folder

`deploy/hardware/<device>/` mirrors the common tree with `config/`, `dependencies/` and `scripts/` — only for real device deltas, using the [common conventions](../what/deployment.md). A device folder describes its overlay in its `README.md`.

## Rules

- Common docs and scripts never mention a specific machine.
- Device facts are recorded only after they are verified on the machine (`inventory.md`), with the status updated in the device `README.md`.
- Device-specific requirement IDs use the `HW-<DEVICE>-n` pattern, e.g. `HW-DELL5300-1`.
- Device overlays must not silently override common behaviour: a conflict is documented in the device `README.md`.

## Adding a new device

1. Create `docs/hardware/<vendor>-<model>/` with `README.md` and `inventory.md` (copy the Latitude 5300 folder as a template).
2. Run the inventory checks on the machine and fill `inventory.md`.
3. Write the device requirements from what the inventory shows (microcode, GPU, Wi-Fi/BT, audio, touch, battery, backlight, panels, suspend).
4. Add `deploy/hardware/<vendor>-<model>/` with `dependencies/`, `scripts/`, `config/` only for real device deltas.
5. Add the device to the table above.

# Applications

**Status:** core decided (D-11); browser and file manager open (O-06, O-07); tool choices open (O-08, O-09)
**Applies to:** hardware-agnostic core

## Purpose

The default applications the setup relies on. Kept deliberately small; everything else is installed ad hoc later.

## Decided

| Role | Choice | Note |
| --- | --- | --- |
| Terminal emulator | `foot` | keybind Super + Return (KEYS-2); launcher Terminal=true target (LAUNCH-4) |
| CLI text editor | `nano` | |
| Login shell | `bash` | |

## Open / deferred

| Role | Status | Notes |
| --- | --- | --- |
| Web browser | Open — O-06 | candidates: firefox, chromium, other |
| File manager | Deferred — O-07 | choice postponed by the user |
| Screenshot tool | Open — O-09 | e.g. grim + slurp (+ satty) / hyprshot |
| Clipboard manager | Open — O-08 | e.g. cliphist / none |
| Image viewer | Later | only if needed (screenshot previews etc.) |
| Media player | Later | |
| PDF viewer | Later | |

## Policy

- Only applications required by the WHAT and the decided roles are installed by the setup scripts; optional apps are installed separately and never hard-wired.
- Each app's user config is a stow package in `hardware-agnostic/config/` (e.g. `foot`).
- Dock pins and default browser are decided when this list is complete; the launcher reads `.desktop` entries, so no app list is hard-coded.

## Acceptance

- `foot` starts from Super + Return and from the launcher; `nano file` works in foot; `echo $SHELL` is `/bin/bash`.
- Every decided app has a stow package or system package entry by the end of the packaging phase.

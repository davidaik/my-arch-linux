# Applications

**Status:** core decided (D-11); browser decided (D-38); file manager decided — Nautilus (D-49); screenshot tool decided — grim + slurp, satty optional (D-51, D-52); clipboard history decided (D-28)
**Applies to:** hardware-agnostic core

## Purpose

The default applications the setup relies on. Kept deliberately small; everything else is installed ad hoc later.

## Decided

| Role | Choice | Note |
| --- | --- | --- |
| Terminal emulator | `foot` | keybind Super + Return (KEYS-2); launcher Terminal=true target (LAUNCH-4) |
| CLI text editor | `nano` | |
| Login shell | `bash` | |
| Web browser | Google Chrome (D-38) | AUR package `google-chrome` (HOW/Phase 10 to decide packaging) |
| File manager | Nautilus (D-49) | GNOME files — GTK app; package and any GNOME runtime deps decided in HOW |
| Screenshot tool | `grim` + `slurp`, with `satty` optional for manual annotation (D-51, D-52) | No automatic annotation step; screenshot keys save directly |

## Open / deferred

| Role | Status | Notes |
| --- | --- | --- |
| Clipboard history | Decided — D-28 (CLIP-1…CLIP-4) | Built in the shell; storage backend decided in HOW (cliphist candidate) |
| Image viewer | Later | only if needed (screenshot previews etc.) |
| Media player | Later | |
| PDF viewer | Later | |

## Policy

- Only applications required by the WHAT and the decided roles are installed by the setup scripts; optional apps are installed separately and never hard-wired.
- Each app's user config is a stow package in `hardware-agnostic/config/` (e.g. `foot`).
- Dock pins are decided when this list is complete; the launcher reads `.desktop` entries, so no app list is hard-coded.

## Acceptance

- `foot` starts from Super + Return and from the launcher; `nano file` works in foot; `echo $SHELL` is `/bin/bash`.
- Every decided app has a stow package or system package entry by the end of the packaging phase.

# dependencies — package lists

One list per component:

- `<component>.txt` — official-repo packages, one pacman package name per line; `#` comments allowed.
- `<component>.aur.txt` — AUR packages, only if ever needed.

Conventions:

- Each file starts with a comment naming the WHAT requirement(s) it serves.
- Installed with `pacman -S --needed - < <component>.txt`.
- Component names follow the WHAT/roadmap: `base`, `system-services`, `hyprland`, `greeter`, `shell`, `power`, `idle`.

Status: empty — lists are drafted per roadmap phase (Phase 3 onward).

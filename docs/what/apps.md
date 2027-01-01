# Applications

**Status:** core decided (D-11); browser decided (D-38, installed by `apps.sh` — D-299); file manager decided — Dolphin (D-49); screenshot tool decided — grim + slurp, satty optional (D-51, D-52); clipboard history decided (D-28); default associations decided (D-76); dock default pins decided (D-146); task manager decided — btop (D-181); shell prompt decided — starship (D-241)
**Applies to:** common core

## Purpose

The default applications the setup relies on. Kept deliberately small; everything else is installed ad hoc later.

## Decided

| Role | Choice | Note |
| --- | --- | --- |
| Terminal emulator | `foot` | keybind Super + Return (KEYS-2); launcher Terminal=true target (LAUNCH-4); `kitty` is the themed secondary terminal for application-appearance parity (D-187) |
| Themed secondary apps | `kitty`, `konsole` | installed with the `theme` stow config and generated kitty/Konsole themes by `hyprland.sh` (D-187); Konsole is Dolphin's terminal panel and uses the generated MaterialYou colour scheme |
| CLI text editor | `nano` | |
| Login shell | `bash` | |
| Shell prompt | `starship` (D-241) | package from `extra`; config in the stowed `starship` package (`~/.config/starship.toml`, dots-hyprland layout), initialised from the repo-owned `~/.bashrc` (stow package `bash`) for interactive shells except `TERM=linux`; its 256-colour prompt indices are mapped to the wallpaper palette roles in the generated foot/kitty themes (D-242) |
| Web browser | Google Chrome (D-38) | AUR package `google-chrome` in `common/dependencies/apps-aur.txt`, installed by `common/scripts/apps.sh` via yay (Phase 10, D-299; verified by `verify-apps.sh`) |
| File manager | Dolphin (D-49) | KDE app — Qt/KDE; themed by the KDE platform theme (`plasma-integration`, `QT_QPA_PLATFORMTHEME=kde`) reading the generated `kdeglobals` (Darkly widget style via AUR `darkly-bin`, breeze-plus icons via AUR `breeze-plus`) + KDE colour scheme; opens with the Places sidebar only (no Folders/Information/Terminal panels — D-246) (D-187, D-238, D-244, D-245) |
| Screenshot tool | `grim` + `slurp`, with `satty` optional for manual annotation (D-51, D-52) | No automatic annotation step; screenshot keys save directly |
| System monitor (Task Manager) | `btop` (D-181) | TUI in `foot` (`foot -e btop`), opened by the session screen's Task Manager tile (SESS-1); dots opens plasma-systemmonitor — not installed in the minimal set |

## Open / deferred

| Role | Status | Notes |
| --- | --- | --- |
| Clipboard history | Decided — D-28 (CLIP-1…CLIP-4) | Built in the shell; storage backend decided in HOW (cliphist candidate) |
| Image viewer | Later | only if needed (screenshot previews etc.) |
| Media player | Later | |
| PDF viewer | Later | |

## Default associations (decided — D-76)

| Trigger | Default application |
| --- | --- |
| `http` / `https` URLs and HTML files | Google Chrome |
| Directories (folders) | Dolphin |
| Other file types | no default in v1 — the chooser dialog is shown; recorded in HOW |

Associations are configured from a repo-owned stow package (`mimeapps.list` / `xdg-mime`); `xdg-open` and apps' "open link"/"open folder" actions honour them.

## Policy

- Only applications required by the WHAT and the decided roles are installed by the setup scripts; optional apps are installed separately and never hard-wired. `kitty` and `konsole` are installed as the themed secondary terminals for the application-appearance parity pass (D-187, D-244), not as default apps (foot stays the default — D-11); Konsole is also Dolphin's terminal dock.
- Each app's user config is a stow package in `common/config/` (e.g. `foot`).
- The bash prompt is `starship` (D-241), configured by `common/config/starship/.config/starship.toml` and enabled from the repo-owned `common/config/bash/.bashrc`; the installer backs up a pre-existing `~/.bashrc` once before stowing.
- Dock default pins (decided — D-146, DOCK-6): Foot (`foot`), Google Chrome (`google-chrome`) and Dolphin (`org.kde.dolphin`) in that order, stored as desktop entry ids in the shell's `pinnedApps` setting; the dock skips pins whose app is not installed yet (Chrome and Dolphin resolve when Phase 10 packages them — D-149), and pin/unpin from the dock's right-click menu changes the list. The launcher reads `.desktop` entries, so no app list is hard-coded.

## Acceptance

- `foot` starts from Super + Return and from the launcher; `nano file` works in foot; `echo $SHELL` is `/bin/bash`.
- A new interactive bash shell shows the starship prompt from `~/.config/starship.toml` (D-241); its colours match the wallpaper-derived Material palette in foot and kitty (D-242).
- Every decided app has a stow package or system package entry by the end of the packaging phase.
- `xdg-open https://example.com` opens Chrome; `xdg-open ~` opens Dolphin; a web link clicked in another app opens Chrome.

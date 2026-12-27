# Reference — dots-hyprland

**Local copy:** `/home/david/projects/dots-hyprland` · **Upstream:** `github.com/end-4/dots-hyprland` · **License:** GPL-3.0
**Status:** reference only. Reviewed 2026-12-28; adopted items are explicit decisions (D-16…D-28). No code copied (D-17).

## What it is

A community Hyprland dotfiles + desktop-shell project. The shell is called **illogical-impulse** (`ii`) and is written in **Quickshell/QML**. It installs an opinionated dependency set through local `illogical-impulse-*` PKGBUILDs on Arch (also Fedora, Gentoo, Nix WIP) and covers bar, sidebars, overview, dock, notifications, OSD, lock screen, screen snip/OCR/recording, wallpaper-driven Material You theming and a runtime-switchable second panel family (`waffle`, a Windows 11 recreation).

Structure:

| Path | Contents |
| --- | --- |
| `dots/.config/` | Hyprland (Lua config: `hyprland.lua` + `hyprland/*.lua`, `custom/` overrides), Quickshell `ii/` (`shell.qml`, `modules/ii/`, `modules/waffle/`, `modules/common/`, `services/`, `panelFamilies/`), foot, fuzzel, matugen, fonts, wlogout, hyprlock, kde-material-you-colors, … |
| `dots-extra/` | Optional extras (fcitx5, emacs theme, fontsets, swaylock, via-nix) |
| `sdata/` | Installer engine + per-distro dependency definitions (`dist-arch/`, …), `subcmd-install/`, `deps-info.md` |
| `setup` | Entry script (`install`, `install-deps`, `install-setups`, `install-files`, `uninstall`, `exp-update`, `exp-merge`, …) |

Notable implementation facts (for reference, **not adopted** at the design level): configs are copied with `rsync` and tracked in an uninstall manifest (we use stow); Hyprland config is Lua (our format is open); network/Bluetooth settings open KDE kcm modules (`plasma-nm`, `bluedevil`) as UIs (we build the menus in Quickshell).

## Adopted — explicitly decided

| Adopted item | Decision |
| --- | --- |
| Visual design language derived from it, including exact reference values for blur, radii, timings and curves; own QML/config written from scratch | D-17 |
| Wallpaper-derived Material You palette (matugen-style), dark default, light theme + toggle | D-18 |
| Material 3 role tokens + layered surface aliases (layer 0/1/2 with hover/active/border) | D-19 |
| Floating pill bar with gaps (default) + solid full-width option in shell settings | D-20 |
| Control center stays an anchored panel under the bar button (not dots' sidebar) | D-21 |
| Blurred translucent surfaces; auto transparency from wallpaper vibrancy | D-22 |
| Rounding proportions (windows 18, scale 12/17/23/30, squircle power 2.5) | D-23 |
| Typography set: Rubik (main), Space Grotesk (titles), JetBrains Mono NF (mono/numbers), Material Symbols Rounded (icons) — note our explicit main-font choice is Rubik, while the reference's current default is Google Sans Flex | D-24 |
| Expressive motion style (bezier spatial/emphasized curves, 200–650 ms) | D-25 |
| Shell features: overview/task switcher, wallpaper selector + theme switcher, clipboard history UI, media controls widget, keybind cheatsheet, screen OCR/translation, screen recording UI, in-shell settings UI | D-26, D-28 |
| Design system delivered as a spec document (`docs/what/design-system.md`); QML token module in later phases | D-27 |

## Explicitly not adopted (v1)

- Installer approach (`rsync`/`cp` + uninstall manifest) — we use GNU stow + per-component scripts (D-13).
- Lua-based Hyprland config — config format is a HOW decision.
- KDE kcm modules (`plasma-nm`, `bluedevil` UIs) for network/Bluetooth — our Wi-Fi/Bluetooth menus are Quickshell UIs.
- Second panel family (`waffle`, Windows-like skin) and runtime panel-family switching.
- Left/right sidebars (AI chat, translator, anime widgets).
- Emoji picker, weather widget, per-app volume, calendar popup.
- On-screen keyboard as a general extra — remains governed by open decision O-10 (touch login/lock).
- Fingerprint, fcitx5, Emacs theme and other `dots-extra` items.
- Any QML/config code copy — we write our own.

## License note

dots-hyprland is GPL-3.0. Under D-17 we adopt design languages and numeric values, not code. If any code were ever adapted from it, GPL-3.0 obligations would apply and that would require its own explicit decision.

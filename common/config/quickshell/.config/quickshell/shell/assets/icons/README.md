# Bundled icon set (D-186)

Monochrome SVG icons shipped with the Quickshell shell config so the machine
needs no icon-package downloads. The set is the same one the dots-hyprland
reference bundles (`dots/.config/quickshell/ii/assets/icons`), copied verbatim
so both look the same:

- `fluent/` — 232 SVG entries (230 files + 2 symlinked aliases, `cloudflare.svg`
  and `cloudflare-filled.svg` → `../cloudflare-dns-symbolic.svg`) from the
  **Microsoft Fluent UI System Icons** family (MIT, see
  `LICENSE-Fluent-MIT.txt`). The files `start-here*`, `system-search-*` and
  `task-view-*` are derived from the *Windows 11* Figma community file by
  Joshua Oghenekaro Okwe, **CC BY 4.0** — see `fluent/README.md` (upstream
  notice, kept unchanged).
- `*-symbolic.svg` — 25 distro, WM and brand logos (23 files + 2 aliases;
  Arch, CachyOS, Debian, EndeavourOS, Fedora, Flatpak, Gentoo, Linux, Manjaro,
  NixOS, Ubuntu, Ubuntu "Nyarch", GitHub, Microsoft, Cloudflare DNS, and the
  AI/brand marks: OpenAI, Gemini/spark, DeepSeek, Mistral, Ollama, OpenRouter).
  Two aliases are relative symlinks kept from upstream:
  `ai-openai-symbolic.svg` → `openai-symbolic.svg`,
  `google-gemini-symbolic.svg` → `spark-symbolic.svg`.
  The marks remain trademarks of their respective projects and are used here
  only to identify them; they come from the upstream projects' artwork and
  public icon sets (SVG Repo, Font Awesome brands, Pictogrammers Material,
  Simple Icons and the distro artwork themselves), as collected by
  dots-hyprland (GPL-3.0 reference repo, assets only).

`shared/Icons.qml` resolves the distro logo from `/etc/os-release` and maps
icon names to paths under `assets/icons`; `shared/BundledIcon.qml` renders one
tinted to the current content colour. `ShellSettings.topLeftIcon` picks the
bar's left logo button icon (`distro` or a bundled logo base name).

To refresh the set, copy the whole `assets/icons` directory from the reference
checkout, update this file if the licence or provenance changed, and re-run
`bash common/scripts/shell.sh` + `bash common/scripts/verify-shell.sh`.

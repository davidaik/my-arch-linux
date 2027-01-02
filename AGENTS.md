# my-arch-linux — agent rules

Reproducible Arch Linux + Hyprland + Quickshell setup. Everything applied to a machine lives in `common/` or `hardware/<device>/`; prose lives in `docs/`. Full conventions: `docs/what/deployment.md`, `docs/roadmap.md`, `docs/what/decisions.md`.

## Never fix a machine without fixing the repo

Any fix made on the installed Arch machine must land in the repo in the same change, so a fresh install and a re-run of `install.sh` reproduce it. This applies to packages, config files, systemd units, kernel options, files under `/etc` and anything else.

- **Installing a package**: never stop at `sudo pacman -S <pkg>`. Add it to the right dependency list and make sure the owning script installs it:
  - common component → `common/dependencies/<component>.txt` (e.g. `hyprland.txt`, `system-services.txt`), justified in a comment, and installed by `common/scripts/<component>.sh`;
  - device-only → `hardware/<device>/dependencies/*.txt` and installed by that overlay's script.
  Then re-run the installer script (it must stay idempotent) instead of leaving the manual install as the only evidence. If the package is a runtime tool used by a script, list it in the dependency file too.
- **A package learned about from a failed run** (e.g. "command not found", missing unit, "not found") is a dependency-list bug first, not a machine fix. Record the cause in the HOW note with the next decision ID.
- **User config**: never create or edit files directly in `~/.config` on the machine — add them to a stow package under `common/config/<package>/` (or `hardware/<device>/config/`), then stow. System config belongs in the matching script.
- **systemd units/services**: if a package ships no unit (or a different one), add the unit to the repo's stow package or the script; never rely on a hand-created unit on one machine.
- **Verify scripts stay in sync**: `verify-*.sh` checks should catch the dependency/config it verifies (e.g. package presence via `pacman -T`, file present via the stow symlink). A fix that breaks a check, or a check that skips a new requirement, is incomplete.

## Host policy — dev host vs the Dell target laptop

Which host the agent is running on decides what it may change. Determine it before any host-changing action (read-only: `cat /sys/class/dmi/id/product_name`, `hostname`, `/etc/os-release`, `git remote -v`); if it is not clearly the Dell Latitude 5300 target laptop, treat it as a non-Dell host and ask.

### On the Dell Latitude 5300 (the target laptop)

The agent may change the host, but every change must also land in the repo in the same change (see "Never fix a machine without fixing the repo" above).

- **Allowed**:
  - Run the repo's scripts against the real `HOME` and real session: `install.sh`, `common/scripts/*.sh`, `verify-*.sh`, `*-checks.sh`, `common/config/*/scripts/*.sh` (`theme-apply.sh`, `session-apply.sh`, `display-apply.sh`, `ocr.sh`, `record.sh`, ...), `hardware/<device>/scripts/*.sh`.
  - Package management driven by the repo dependency lists: `pacman -S`, `pacman -Rns`, `pacman -Syu`, `yay -S`.
  - `stow` packages and asset copies into `~/.config`, `~/.local/share`, `~/.cache` as the scripts do.
  - Session and service actions: `systemctl`, `loginctl`, `hyprctl reload`/`eval`, `gsettings set`/`reset`, `dconf write`/`load`, `pkill` of session processes (shell restart, hyprpaper, etc.).
  - Installing a package discovered from a failed run, provided it is added to the owning dependency list in the same change and the installer is re-run.
- **Still forbidden**:
  - Disk / base-install commands: `common/scripts/base.sh`, `archinstall`, partitioning, `mkfs`, writes to raw block devices.
  - Destructive deletes outside what the repo scripts create: `rm -rf` on user data, `/etc`, or `~/.config` trees; prefer fixing the repo and re-running the idempotent script.
  - Destructive git operations: force push, `reset --hard`, branch deletion.
- **Passwords and secrets**: never route passwords, keys or passphrases through the model or the ask-questions tool; commands needing a password must prompt the user at the terminal (do not hang on `sudo`/`su` without a non-interactive check).
- **Still required**: say exactly what was changed on the host, keep `verify-*.sh` and `*-checks.sh` in sync, re-run the installer and verification after a fix, and commit the generated reports.

### On every other host (the dev host, CI, ...)

The agent must **never run any command, script or tool that changes the host system** it is running on.

- **Forbidden**, even "just to test" or "to clean up": `gsettings set`/`reset`, `dconf write`/`load`, `xrdb`, `xset`, `systemctl`, `loginctl`, `pacman`/`apt`/`pacman -S` (install or remove), `stow`, `chmod`/`chown`, `cp`/`mv`/`rm`/`install`/`mkdir` outside the repo checkout (no writes to `~/.config`, `~/.cache`, `~/.local`, `/etc`, `/usr`, `~/.bash_history`, the session DBus), and any project script (`install.sh`, `verify.sh`, `common/scripts/*.sh`, `common/config/*/scripts/*.sh` such as `theme-apply.sh`, `session-apply.sh`, `display-apply.sh`) run against the real `HOME` or real session.
- **Testing a script** is allowed only in a throwaway sandbox: a fresh `mktemp -d` used as `HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`, `XDG_STATE_HOME`, `XDG_RUNTIME_DIR` and first on `PATH`; every external command the script may call (`gsettings`, `dconf`, `hyprctl`, `matugen`, `hyprpaper`, `notify-send`, `systemctl`, `qs`, ...) replaced by a fake executable that only logs its arguments; delete the sandbox when done. If a script cannot be isolated this way, do not run it — read it and validate statically (`bash -n`, grep) instead.
- **Clones and downloads** go into a `mktemp -d` directory and are removed afterwards; never leave files in `/tmp` or the home directory.
- The user runs the installers and verification scripts on the target machine; the agent never does.

### On any host

- **Read-only inspection is fine**: `cat`, `ls`, `find`, `grep`, `stat`, `git log/status/diff`, `bash -n`, `gsettings get`/`list-*`, `dconf read/dump`, `dpkg -l`, `command -v`, `diff`, `md5sum`.
- If a test or script accidentally touches a host where it was not allowed, say so explicitly and immediately, report exactly what changed, and revert it only with the user's approval.

## Scripts and files

- Scripts are stored **non-executable (mode 644)**, run as `bash <script>.sh` — never `chmod +x`; where a script invokes another script or itself, call it through `bash`.
- Script rules: `set -euo pipefail`, idempotent, checks prerequisites, `sudo` only for system steps, no secrets, fails loudly; reports go to `docs/reports/<date>-<script>.txt` via the existing report-capture block.
- Dependency lists: one pacman package per line, `#` comments allowed, header comment naming the WHAT requirement(s) and decision IDs.
- Reports are generated evidence; commit them with the closing docs update.

## Shell surfaces — appearance settings apply everywhere

A new or changed shell surface (layer window, popup or standalone window such as Settings and Files) must follow the shared appearance settings in the same change, without the user asking for each one:

- **Blur**: a translucent surface gets a blur rule in `common/config/hypr/.config/hypr/modules/rules.lua`. Layer windows: `blur = true` with `ignore_alpha = 0.02`, plus `BackgroundEffect.blurRegion` in the QML when the surface has a shadow. Animate it with `SurfaceMotion` and `no_anim` in its rule (D-357, see `DateTimePanel.qml`), not with Hyprland's closing animation, which blurs the shadow. Standalone windows: `no_blur = false` for their title, after the general `no_blur` rule, and never a fully opaque background (`maxWindowAlpha`, D-321). "Behind panels" (D-319) then works without further rules.
- **Transparency**: take the background from the palette in `Theme.c`, never a fixed colour or alpha: `colLayer0` for blurred layers, a `windowTransparency` colour like `colFilesWindow` for blurred windows, `colLayer0NoBlur` for surfaces that deliberately have no blur (D-320).
- **Everything else**: dark/light and high contrast through `Theme.c`, font scale through `Theme.fs()`, Reduce motion through `Theme.motion()`, shadows through `StyledRectangularShadow`.
- **A new appearance setting** must reach every existing surface, not only the one being discussed: list them (`grep -rn "WlrLayershell.namespace\|ApplicationWindow" common/config/quickshell`) and check each one.
- **Exceptions** need a reason in a comment or decision. The overlays without a blur rule (launcher, overview, clipboard, ...) are an existing one, see the note in `rules.lua`; ask before changing them.
- **Check it**: add the rule to the matching `verify-*.sh`, and on the Dell look at a screenshot with Transparency at 100%, in both "Behind panels" modes and with Blur off.

## Docs and decisions

- WHAT-level decisions live in `docs/what/decisions.md`; HOW-level choices made while implementing a phase become the next `D-<n>` decision and are recorded in `docs/how/<NN>-<phase>.md`.
- User decisions must be recorded (new `D-<n>` entry) or amended (update the existing entry) in `docs/what/decisions.md` as they are made — in the same change, not deferred to phase close-out. If a user decision supersedes or changes an earlier one, amend that entry (note what it supersedes) rather than leaving the old decision misleading.
- If a change about to be made conflicts with an earlier decision (e.g. in `docs/what/decisions.md` or a HOW note), confirm with the user before making it.
- Each phase ends with: roadmap status updated, HOW note outcome updated, decision register, WHAT doc touched if behaviour changed, install guide updated.
- `docs/feature-comparison-with-dots-hyprland.md` is the living comparison with the reference dots-hyprland clone: whenever any feature, component, UI surface, visual style, animation, font, sound or other capability is added, changed or removed in my-arch-linux, update the affected row(s) — and re-estimate the Parity percentage — in the same change.
- Mention the requirement IDs affected (e.g. SESSION-3, D-86) in commit messages.

## Where things run

- On the Dell Latitude 5300 target laptop, `verify.sh`, `pacman`, `hyprctl` and the Arch scripts work and may be run per the host policy above.
- On any other host (the dev host, CI), limit validation to `bash -n`, reading config, and running `verify-hyprland.sh`-style static checks that do not need Arch.
- Never claim a script passed on hardware you cannot reach; say which checks ran where.

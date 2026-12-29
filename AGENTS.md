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

## Never modify the host system

The agent must **never run any command, script or tool that changes the host system** it is running on. This holds on every host, including the dev host and the installed Arch machine.

- **Forbidden**, even "just to test" or "to clean up": `gsettings set`/`reset`, `dconf write`/`load`, `xrdb`, `xset`, `systemctl`, `loginctl`, `pacman`/`apt`/`pacman -S` (install or remove), `stow`, `chmod`/`chown`, `cp`/`mv`/`rm`/`install`/`mkdir` outside the repo checkout (no writes to `~/.config`, `~/.cache`, `~/.local`, `/etc`, `/usr`, `~/.bash_history`, the session DBus), and any project script (`install.sh`, `verify.sh`, `common/scripts/*.sh`, `common/config/*/scripts/*.sh` such as `theme-apply.sh`, `session-apply.sh`, `display-apply.sh`) run against the real `HOME` or real session.
- **Read-only inspection is fine**: `cat`, `ls`, `find`, `grep`, `stat`, `git log/status/diff`, `bash -n`, `gsettings get`/`list-*`, `dconf read/dump`, `dpkg -l`, `command -v`, `diff`, `md5sum`.
- **Testing a script** is allowed only in a throwaway sandbox: a fresh `mktemp -d` used as `HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`, `XDG_STATE_HOME`, `XDG_RUNTIME_DIR` and first on `PATH`; every external command the script may call (`gsettings`, `dconf`, `hyprctl`, `matugen`, `hyprpaper`, `notify-send`, `systemctl`, `qs`, ...) replaced by a fake executable that only logs its arguments; delete the sandbox when done. If a script cannot be isolated this way, do not run it — read it and validate statically (`bash -n`, grep) instead.
- **Clones and downloads** go into a `mktemp -d` directory and are removed afterwards; never leave files in `/tmp` or the home directory.
- If a test or script accidentally touches the host, say so explicitly and immediately, report exactly what changed, and revert it only with the user's approval.
- The user runs the installers and verification scripts on the target machine; the agent never does.

## Scripts and files

- Scripts are stored **non-executable (mode 644)**, run as `bash <script>.sh` — never `chmod +x`; where a script invokes another script or itself, call it through `bash`.
- Script rules: `set -euo pipefail`, idempotent, checks prerequisites, `sudo` only for system steps, no secrets, fails loudly; reports go to `docs/reports/<date>-<script>.txt` via the existing report-capture block.
- Dependency lists: one pacman package per line, `#` comments allowed, header comment naming the WHAT requirement(s) and decision IDs.
- Reports are generated evidence; commit them with the closing docs update.

## Docs and decisions

- WHAT-level decisions live in `docs/what/decisions.md`; HOW-level choices made while implementing a phase become the next `D-<n>` decision and are recorded in `docs/how/<NN>-<phase>.md`.
- Each phase ends with: roadmap status updated, HOW note outcome updated, decision register, WHAT doc touched if behaviour changed, install guide updated.
- Mention the requirement IDs affected (e.g. SESSION-3, D-86) in commit messages.

## Where things run

- The current dev host is not the Arch laptop — `bash ../verify.sh`, `pacman`, `hyprctl` and the Arch scripts only work on the installed Arch machine. On other hosts limit validation to `bash -n`, reading config, and running `verify-hyprland.sh`-style static checks that do not need Arch.
- Never claim a script passed on hardware you cannot reach; say which checks ran where.

# 10 — Packaging and reproducibility

**Roadmap phase:** [Phase 10](../roadmap.md#phase-10--packaging-and-reproducibility)
**Status:** in progress (D-177, D-299) — the AUR helper bootstrap landed and the
default-apps component installs Google Chrome from the AUR; the `mimeapps.list`
stow package (D-76) and the remaining packaging items are next. Verified on the
Dell Latitude 5300 (2026-12-30): `verify-yay.sh` **14 PASS / 0 FAIL**;
2027-01-01: `verify-apps.sh` and `apps.sh` reports committed.

This note records how the remaining packaging gaps are closed so a fresh machine
reaches the full WHAT using only this repo.

## Files

| File | Role |
| --- | --- |
| [`common/dependencies/yay.txt`](../../common/dependencies/yay.txt) | yay build toolchain: `base-devel`, `go`, `git` (D-177) |
| [`common/scripts/yay.sh`](../../common/scripts/yay.sh) | AUR helper bootstrap: installs the toolchain, clones the AUR `yay` package into a temp dir, builds it with `makepkg`, installs with `pacman -U`, skips when yay is already installed; nothing yay-related is vendored in the repo; report `docs/reports/<date>-yay.txt` |
| [`common/scripts/verify-yay.sh`](../../common/scripts/verify-yay.sh) | Automated verification (14 checks) of the repo-not-vendored check, AUR/temp-dir bootstrap, toolchain, installed yay and wiring |
| [`install.sh`](../../install.sh), [`verify.sh`](../../verify.sh) | `yay.sh` runs **first** on the installed system, before Phase 2; `verify-yay.sh` runs right after `verify-base.sh` |
| [`common/dependencies/apps.txt`](../../common/dependencies/apps.txt) | default-app repo packages — none today (foot/starship/btop/nano/bash are listed by their components); keeps the component self-contained (D-299) |
| [`common/dependencies/apps-aur.txt`](../../common/dependencies/apps-aur.txt) | default-app AUR packages: `google-chrome` (D-38) |
| [`common/scripts/apps.sh`](../../common/scripts/apps.sh) | installs `apps.txt` with `pacman -Syu --needed` and `apps-aur.txt` with `yay -S --needed`, asserts each package; report `docs/reports/<date>-apps.txt` |
| [`common/scripts/verify-apps.sh`](../../common/scripts/verify-apps.sh) | checks the dependency list, installed `google-chrome`/binary/desktop entry and wiring; report `docs/reports/<date>-verify-apps.txt` |

## Decisions (D-177, supersedes D-169)

Full text in the [decision register](../what/decisions.md).

| Decision | Choice |
| --- | --- |
| D-169 | **Superseded by D-177.** Had yay vendored in the repo as a pinned PKGBUILD copy under `common/packages/yay/` |
| D-177 | AUR helper bootstrap: yay is **not packaged with the repo** — `common/scripts/yay.sh` installs the build toolchain (`common/dependencies/yay.txt`), skips when yay is already installed, otherwise clones `https://aur.archlinux.org/yay.git` (`git clone --depth 1`) into a throwaway `mktemp -d` (removed by an `EXIT` trap), builds with `makepkg --syncdeps --noconfirm --cleanbuild`, installs the main package with `sudo pacman -U --noconfirm --needed` and asserts `yay --version`; it runs **first** on the installed system in `install.sh` — before Phase 2 — so any later phase can install AUR packages (e.g. `google-chrome`, D-38, in Phase 10); `verify-yay.sh` is wired into `verify.sh` right after `verify-base.sh` and checks that `common/packages/yay` is absent |

## AUR helper (yay) bootstrap (D-177)

Status: done and verified on the Dell Latitude 5300 (2026-12-30):
`verify-yay.sh` **14 PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-yay.txt`).

- Why first: Phase 10 packages `google-chrome` from the AUR (D-38), and any
  later AUR package needs an AUR helper that a fresh install has not got. A
  manual `git clone https://aur.archlinux.org/yay.git && makepkg -si` on one
  machine is exactly the "fix the machine without fixing the repo" case AGENTS.md
  forbids; the install belongs in the setup scripts.
- Not packaged with the repo: yay is an external AUR package, not one of ours,
  so the repo only carries the bootstrap script and the build-toolchain list.
  D-169's pinned `common/packages/yay/` copy was removed (D-177); the repo holds
  no `PKGBUILD`, no source tarball and no binary for yay.
- How `yay.sh` works: prerequisite checks (installed Arch, non-root, pacman,
  makepkg, git, sudo); `sudo pacman -Syu --needed` on `common/dependencies/yay.txt`;
  if `pacman -Q yay` succeeds and `yay` is on PATH print "already installed —
  skipping the build" and stop there; otherwise `mktemp -d`, `git clone --depth 1
  https://aur.archlinux.org/yay.git`, `makepkg --syncdeps --noconfirm
  --cleanbuild`, install the main package (the debug package is skipped) with
  `sudo pacman -U --noconfirm --needed`, then assert `pacman -Q yay` and
  `yay --version`. The temp dir is removed by an `EXIT` trap. Report:
  `docs/reports/<date>-yay.txt`.
- `verify-yay.sh` checks: `common/packages/yay` is absent, `yay.sh` clones
  `aur.archlinux.org/yay.git` and uses `mktemp -d`, the dependency list lists
  `base-devel`/`go`/`git` and they are installed (`pacman -T`), `yay` is
  installed and on PATH, `yay --version` succeeds, `install.sh` runs `yay.sh`
  before `hardware/<device>/scripts/hardware.sh` (Phase 2) and `verify.sh` runs
  `verify-yay.sh`. Report: `docs/reports/<date>-verify-yay.txt`.
- Device run: the Dell already had `yay 13.1.1-1` installed, so `yay.sh`'s
  build branch was not exercised on the device; it was syntax-checked (`bash -n`)
  and the script is non-destructive when yay is present. A fresh install will
  exercise the clone/build path; `verify-yay.sh` catches a missing yay.
- Cleanup: the stray untracked AUR clone at the repo root (`yay/`, with `pkg/`,
  `src/` and built packages) was deleted (D-177).

## Default applications — Google Chrome (D-38, D-299)

Status: done on the Dell Latitude 5300 (2027-01-01): `bash common/scripts/apps.sh`
installed `google-chrome` from the AUR and `verify-apps.sh` passed
(`docs/reports/2027-01-01-apps.txt`, `docs/reports/2027-01-01-verify-apps.txt`).

- User request (2027-01-01): install Chrome on the Dell. `google-chrome` was
  already the decided browser (D-38) and default for `http`/`https`/HTML (D-76)
  and a dock default pin (D-146), but no script installed it yet. Per AGENTS.md
  the machine install landed in the repo: `apps-aur.txt` + `apps.sh` +
  `verify-apps.sh`, wired into `install.sh` (Phase 10, before Phase 12 Files)
  and `verify.sh` (before `verify-files.sh`).
- `apps.sh` installs `apps.txt` (repo packages — none today, the decided repo
  apps are listed by their own components) with `sudo pacman -Syu --needed` and
  `apps-aur.txt` with `yay -S --needed` (requires the yay bootstrap of D-177),
  then asserts `pacman -Q` for every listed package. Idempotent: re-running
  skips installed packages. Report `docs/reports/<date>-apps.txt`.
- `verify-apps.sh` checks: `apps-aur.txt` lists `google-chrome`, `apps.sh` calls
  `yay -S --needed`, the package is installed, the binary is on PATH, the
  `google-chrome.desktop` entry exists (dock pin), and `install.sh`/`verify.sh`
  wire the component in.
- Existing pieces pick Chrome up without changes: the stowed
  `~/.config/chrome-flags.conf` wayland flags (D-187), the `google-chrome` dock
  pin (D-146) and, once the `mimeapps.list` stow package lands, the default web
  associations (D-76).
- Also fixed in `install.sh`: the final `die "unsupported environment"` was
  unconditional after the phase blocks, so a successful installed-system run
  exited non-zero; it now sits in the `else` branch of the installed-Arch
  check.

## Quickshell rebuild (D-315)

`quickshell --version --verbose` prints both Qt versions. After a system update
that brings a new Qt, run `bash common/scripts/rebuild-quickshell.sh`, then log
out and back in. It uses the PKGBUILD tagged with the installed version on Arch's
GitLab. The local build has the same version as the official one, so reinstalling
`quickshell` without `--needed` brings the mismatch back; run the script again.
If the downloaded source does not match Arch's checksum, the script makes the
tarball from the upstream git tag (`git archive` with git's own gzip and the
prefix `quickshell/`). This gives the same file, byte for byte, as the one Arch
packaged, and makepkg checks it again; if it still differs, the script stops.
Cause (2027-01-01): git.outfoxxed.me changed the folder name inside its generated
tarballs to `quickshell-<commit>`.

Report: `docs/reports/<date>-rebuild-quickshell.txt`.

## Remaining Phase 10 work

- Default apps: the `mimeapps.list` stow package (D-76 — directory row
  superseded by D-252/Files) and the application config stow packages; the
  Chrome package list and `apps.sh` / `verify-apps.sh` landed with D-299.
- Consolidation pass over stow packages, dependency lists and scripts (scripts
  are already mode 644; dependency lists already carry header comments).
- Write-system scripts (`/etc`, services) audit, idempotency re-run of every
  script, fresh-install dry run, and the Phase 10 close-out.

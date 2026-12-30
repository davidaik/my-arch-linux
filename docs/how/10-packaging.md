# 10 — Packaging and reproducibility

**Roadmap phase:** [Phase 10](../roadmap.md#phase-10--packaging-and-reproducibility)
**Status:** in progress (D-177, supersedes D-169) — the AUR helper bootstrap
landed; the default apps/MIME package (D-38, D-49, D-76) is next. Verified on
the Dell Latitude 5300 (2026-12-30): `verify-yay.sh` **14 PASS / 0 FAIL**.

This note records how the remaining packaging gaps are closed so a fresh machine
reaches the full WHAT using only this repo.

## Files

| File | Role |
| --- | --- |
| [`common/dependencies/yay.txt`](../../common/dependencies/yay.txt) | yay build toolchain: `base-devel`, `go`, `git` (D-177) |
| [`common/scripts/yay.sh`](../../common/scripts/yay.sh) | AUR helper bootstrap: installs the toolchain, clones the AUR `yay` package into a temp dir, builds it with `makepkg`, installs with `pacman -U`, skips when yay is already installed; nothing yay-related is vendored in the repo; report `docs/reports/<date>-yay.txt` |
| [`common/scripts/verify-yay.sh`](../../common/scripts/verify-yay.sh) | Automated verification (14 checks) of the repo-not-vendored check, AUR/temp-dir bootstrap, toolchain, installed yay and wiring |
| [`install.sh`](../../install.sh), [`verify.sh`](../../verify.sh) | `yay.sh` runs **first** on the installed system, before Phase 2; `verify-yay.sh` runs right after `verify-base.sh` |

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

## Remaining Phase 10 work

- Default apps: `dolphin` + `google-chrome` (AUR, via the yay installed above)
  dependency lists, `apps.sh` / `verify-apps.sh`, the `foot` and Dolphin config
  stow packages, and the `mimeapps.list` stow package (D-49, D-38, D-76).
- Consolidation pass over stow packages, dependency lists and scripts (scripts
  are already mode 644; dependency lists already carry header comments).
- Write-system scripts (`/etc`, services) audit, idempotency re-run of every
  script, fresh-install dry run, and the Phase 10 close-out.

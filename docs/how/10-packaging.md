# 10 — Packaging and reproducibility

**Roadmap phase:** [Phase 10](../roadmap.md#phase-10--packaging-and-reproducibility)
**Status:** in progress (D-169) — the AUR helper bootstrap landed; the default
apps/MIME package (D-38, D-49, D-76) is next. Verified on the Dell Latitude 5300
(2026-12-30): `verify-yay.sh` **17 PASS / 0 FAIL**.

This note records how the remaining packaging gaps are closed so a fresh machine
reaches the full WHAT using only this repo.

## Files

| File | Role |
| --- | --- |
| [`common/packages/yay/`](../../common/packages/yay/) | Pinned AUR `yay` package: `PKGBUILD`, `.SRCINFO` (13.1.1-1), `README.md` with origin, license and sha256 (D-169) |
| [`common/dependencies/yay.txt`](../../common/dependencies/yay.txt) | yay build toolchain: `base-devel`, `go`, `git` (D-169) |
| [`common/scripts/yay.sh`](../../common/scripts/yay.sh) | AUR helper bootstrap: installs the toolchain, builds the pinned PKGBUILD with `makepkg` in a temp dir, installs with `pacman -U`, skips when the pinned version is already installed; report `docs/reports/<date>-yay.txt` |
| [`common/scripts/verify-yay.sh`](../../common/scripts/verify-yay.sh) | Automated verification (17 checks) of the pinned files, toolchain, installed version and wiring |
| [`install.sh`](../../install.sh), [`verify.sh`](../../verify.sh) | `yay.sh` runs **first** on the installed system, before Phase 2; `verify-yay.sh` runs right after `verify-base.sh` |

## Decisions (D-169)

Full text in the [decision register](../what/decisions.md).

| Decision | Choice |
| --- | --- |
| D-169 | AUR helper bootstrap: yay is part of the repo as a pinned PKGBUILD copy under `common/packages/yay/` (not a submodule, no checked-out AUR clone, no binary in git); `common/dependencies/yay.txt` lists the build toolchain (`base-devel`, `go`, `git`); `common/scripts/yay.sh` installs the toolchain, builds in a throwaway `mktemp -d` with `makepkg --noconfirm --cleanbuild` (sha256sum verified by makepkg), installs the resulting package with `sudo pacman -U --noconfirm --needed`, and skips the build when `pacman -Q yay` already matches the pinned `pkgver-pkgrel`; it runs **first** on the installed system in `install.sh` — before Phase 2 — so any later phase can install AUR packages (e.g. `google-chrome`, D-38, in Phase 10); `verify-yay.sh` is wired into `verify.sh` right after `verify-base.sh` |

## AUR helper (yay) bootstrap (D-169)

Status: done and verified on the Dell Latitude 5300 (2026-12-30):
`verify-yay.sh` **17 PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-yay.txt`).

- Why first: Phase 10 packages `google-chrome` from the AUR (D-38), and any
  later AUR package needs an AUR helper that a fresh install has not got. A
  manual `git clone https://aur.archlinux.org/yay.git && makepkg -si` on one
  machine is exactly the "fix the machine without fixing the repo" case AGENTS.md
  forbids.
- Why a pinned PKGBUILD and not a clone: the build must not depend on the AUR
  state at install time, and build output must not land in the repo checkout.
  `common/packages/yay/` holds the exact `PKGBUILD` and `.SRCINFO` (AUR commit
  `3df9b5e`, yay `13.1.1-1`, source
  `https://github.com/Jguer/yay/archive/v13.1.1.tar.gz`, sha256
  `5a237620eba62a57f262b4d77b37850cea4fa0beda474c9d3673956a5314a093`), with
  origin, license and checksum in its `README.md`.
- How `yay.sh` works: prerequisite checks (installed Arch, non-root, pacman,
  makepkg, sudo); `sudo pacman -Syu --needed` on `common/dependencies/yay.txt`;
  read `pkgver`/`pkgrel` from the pinned PKGBUILD; if `pacman -Q yay` matches
  `13.1.1-1` print "already installed — skipping the build" and stop there;
  otherwise copy `PKGBUILD` + `.SRCINFO` to `mktemp -d`, run
  `makepkg --noconfirm --cleanbuild` there (makepkg downloads the tarball and
  verifies the sha256sum), install the main package (the debug package is
  skipped) with `sudo pacman -U --noconfirm --needed`, then assert
  `pacman -Q yay` equals the pinned version and `yay --version` runs. The temp
  dir is removed by an `EXIT` trap. Report: `docs/reports/<date>-yay.txt`.
- `verify-yay.sh` checks: the pinned `PKGBUILD`/`.SRCINFO` exist, `pkgname="yay"`,
  a 64-hex `sha256sums` in both, the version is readable from the PKGBUILD, the
  dependency list lists `base-devel`/`go`/`git` and they are installed
  (`pacman -T`), `yay` is installed at the pinned version and on PATH,
  `yay --version` succeeds, `install.sh` runs `yay.sh` before
  `hardware/<device>/scripts/hardware.sh` (Phase 2) and `verify.sh` runs
  `verify-yay.sh`. Report: `docs/reports/<date>-verify-yay.txt`.
- Device run: the Dell already had `yay 13.1.1-1` installed by hand, so
  `yay.sh`'s build branch was not exercised on the device — the script was
  syntax-checked (`bash -n`) and the pinned PKGBUILD is byte-identical to the
  AUR one the existing binary was built from. A fresh install will exercise the
  build path; `verify-yay.sh` catches a mismatch.
- Cleanup: the ad-hoc AUR clone that was sitting untracked at the repo root
  (`yay/`, with `pkg/`, `src/` and built packages) is not part of the repo and
  should be deleted once the repo copy is committed.

## Remaining Phase 10 work

- Default apps: `dolphin` + `google-chrome` (AUR, via the yay installed above)
  dependency lists, `apps.sh` / `verify-apps.sh`, the `foot` and Dolphin config
  stow packages, and the `mimeapps.list` stow package (D-49, D-38, D-76).
- Consolidation pass over stow packages, dependency lists and scripts (scripts
  are already mode 644; dependency lists already carry header comments).
- Write-system scripts (`/etc`, services) audit, idempotency re-run of every
  script, fresh-install dry run, and the Phase 10 close-out.

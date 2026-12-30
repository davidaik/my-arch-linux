# yay — pinned AUR helper package

The AUR helper `yay` (https://github.com/Jguer/yay), built on the machine from a
pinned copy of its AUR `PKGBUILD` — not from a live AUR checkout (D-169).

| File | Origin |
| --- | --- |
| `PKGBUILD` | AUR `yay` 13.1.1-1 (`https://aur.archlinux.org/cgit/aur.git/tree/PKGBUILD?h=yay`, commit `3df9b5e`), upstream https://github.com/Jguer/yay |
| `.SRCINFO` | Same AUR commit (`makepkg --printsrcinfo`) |

- **Version:** `13.1.1-1`
- **License:** GPL-3.0-or-later (the package's own `license=()`)
- **Source tarball:** `https://github.com/Jguer/yay/archive/v13.1.1.tar.gz`
- **sha256sum:** `5a237620eba62a57f262b4d77b37850cea4fa0beda474c9d3673956a5314a093`

Installed by [`common/scripts/yay.sh`](../../scripts/yay.sh), which builds the
package with `makepkg` in a throwaway temp directory and installs it with
`pacman -U`. Build toolchain: [`common/dependencies/yay.txt`](../../dependencies/yay.txt).

## Updating the pin

1. Replace `PKGBUILD` and `.SRCINFO` with the AUR versions (and the `# Decisions`
   comment at the top of `PKGBUILD`).
2. Re-run `bash common/scripts/yay.sh` — it rebuilds only when the pinned
   version differs from the installed one.
3. Re-run `bash common/scripts/verify-yay.sh`, commit, and record the version
   bump in `docs/how/10-packaging.md`.

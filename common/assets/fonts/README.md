# Bundled fonts

Design-system font files that are not in the official Arch repositories (D-24,
D-106, D-171). `common/scripts/greeter.sh` installs them into
`/usr/local/share/fonts/greeter/` (system-wide, so the greeter user sees them)
with a sha256 check, and installs the matching `OFL.txt` next to them.

| Directory | Family | Source (pinned commit) | sha256 |
| --- | --- | --- | --- |
| `GoogleSansFlex/` | Google Sans Flex (variable: `GRAD`, `ROND`, `opsz`, `slnt`, `wdth`, `wght`) | `end-4/google-sans-flex` `251aa5abd30496368f634e54ce2a508fe5a2fdfa`, `GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf` (the file dots-hyprland's installer pulls) | `2510a8b7a24beb1fe8163e9a49813ccfe96b5453444b9443d42665ca4fa320c9` |
| `ReadexPro/` | Readex Pro (variable: `HEXP`, `wght`) | `google/fonts` `edd5662b010dc0319ce8e9b02970fed8d85cd129`, `ofl/readexpro/ReadexPro[HEXP,wght].ttf` | `268bba7e1e8f3b14d798b3fb0e40ebaa3fc39308c9ac0020e2faf6df181cc30e` |
| `SpaceGrotesk/` | Space Grotesk (variable, wght 300–700) | `google/fonts` `2861cb7b12f90c0a294a12ed666e381e2211872f`, `ofl/spacegrotesk/SpaceGrotesk[wght].ttf` | `acad6de1fc93436f5c0f1f4137751ef04f1aea3063e7036535970ffcfbd79f72` |

All bundled fonts are licensed under the **SIL Open Font License 1.1** — the
license text ships next to each font as `OFL.txt`; keep it with the font file.

Google Sans Flex is not on Google Fonts or in the Arch repositories; the
`end-4/google-sans-flex` repository is where dots-hyprland downloads it from
(`sdata/subcmd-install/3.files.sh`, `install_google_sans_flex`). Our copy is the
same file, pinned and sha256-checked, so installs need no network.

The other two design-system families are installed as packages:
`ttf-material-symbols-variable` (Material Symbols Rounded) and
`ttf-jetbrains-mono-nerd` (JetBrains Mono NF).

To update a font: replace the file from a newer pinned commit, update its sha256
here and in `common/scripts/greeter.sh`, and re-run
`bash common/scripts/greeter.sh`.

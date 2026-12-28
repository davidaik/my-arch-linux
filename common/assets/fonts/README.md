# Bundled fonts

Design-system font files that are not in the official Arch repositories (D-24,
D-106). `common/scripts/greeter.sh` installs them into
`/usr/local/share/fonts/greeter/` (system-wide, so the greeter user sees them)
with a sha256 check, and installs the matching `OFL.txt` next to them.

| Directory | Family | Source (pinned google/fonts commit) | sha256 |
| --- | --- | --- | --- |
| `Rubik/` | Rubik (variable, wght 300–900) | `google/fonts` `765b99f8e53c5919b24c2dac03ee16c835a9b197`, `ofl/rubik/Rubik[wght].ttf` | `1b3a7437ba2af80e465e773ed60c5036d1ba6ace492d89046dbcf18fb31e4e88` |
| `SpaceGrotesk/` | Space Grotesk (variable, wght 300–700) | `google/fonts` `2861cb7b12f90c0a294a12ed666e381e2211872f`, `ofl/spacegrotesk/SpaceGrotesk[wght].ttf` | `acad6de1fc93436f5c0f1f4137751ef04f1aea3063e7036535970ffcfbd79f72` |

Both fonts are licensed under the **SIL Open Font License 1.1** — the license
text ships next to each font as `OFL.txt`; keep it with the font file.

The other two design-system families are installed as packages:
`ttf-material-symbols-variable` (Material Symbols Rounded) and
`ttf-jetbrains-mono-nerd` (JetBrains Mono NF).

To update a font: replace the file from a newer pinned google/fonts commit,
update its sha256 here and in `common/scripts/greeter.sh`, and re-run
`bash common/scripts/greeter.sh`.

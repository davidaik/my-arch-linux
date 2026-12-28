# Phase 2 verification reports — Dell Latitude 5300

Raw output from the Phase 2 scripts run on the installed laptop (see [docs/how/02-hardware.md](../../../how/02-hardware.md)). Each script writes a dated report here when run from a repo checkout, so the run can be committed and reviewed.

| File pattern | Script | Contents |
| --- | --- | --- |
| `<date>-hardware.txt` | `hardware/dell-latitude-5300/scripts/hardware.sh` | Device package install and charge-threshold result |
| `<date>-inventory.md` | `hardware/dell-latitude-5300/scripts/inventory.sh` | Current value behind every row of [inventory.md](../inventory.md) |
| `<date>-verify-hardware.txt` | `hardware/dell-latitude-5300/scripts/verify-hardware.sh` | Automated PASS/FAIL checks and the remaining manual checks |
| `<date>-manual-checks.txt` | `hardware/dell-latitude-5300/scripts/manual-checks.sh` | Interactive manual check results (GPU runtime, audio, suspend, Fn keys, monitor, touch, battery) |
| `<date>-audio-checks.txt` | `hardware/dell-latitude-5300/scripts/audio-checks.sh` | Audio diagnosis results (mixer state, `/dev/snd` holders, kernel messages, speaker test, microphone peak) |

Notes:

- Running a script twice on the same day overwrites that day's report.
- `NO_REPORT=1` skips writing a report; `REPORT_DIR=<dir>` writes it somewhere else.
- Reports are generated evidence, not a replacement for updating [inventory.md](../inventory.md), the device [README.md](../README.md) and the roadmap when a phase closes.

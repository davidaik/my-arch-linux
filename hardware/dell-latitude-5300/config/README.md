# config — Dell Latitude 5300

GNU stow packages with device-specific config or overrides, applied after the hardware-agnostic packages.

Candidates:

- Hyprland monitor rules: `eDP-1` 1920x1080@60 Hz scale 1 (D-66) and external connectors `HDMI-A-1`/`DP-1`/`HDMI-A-2` extending right (D-67) if they end up device-specific rather than part of the general `hypr` package
- Reduced blur/animation settings if the UHD 620 iGPU needs it

Any override of hardware-agnostic config must be documented in [README.md](../README.md).

Status: empty — planned.

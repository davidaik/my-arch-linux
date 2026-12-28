# config — GNU stow packages

One directory per component/app, mirroring `$HOME` paths. Example layout once populated:

```text
config/
├── hypr/.config/hypr/...
├── quickshell/.config/quickshell/...
├── foot/.config/foot/...
└── hyprlock/.config/hypr/...
```

- Linked into `$HOME` with GNU stow — symlinks, never copies.
- Package names follow the component they configure.
- System files under `/etc` are **not** stowed; the matching script in `../scripts/` writes them.

Status: empty — packages are created in roadmap Phases 4–9.

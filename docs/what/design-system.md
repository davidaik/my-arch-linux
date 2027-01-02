# Design system

**Status:** decided — D-17…D-25, D-27, D-36, D-39, D-40, D-46 (type/size), D-47 (motion), D-48 (state mixes), D-75 (app appearance), D-81 (accessibility), D-170 (dots-hyprland bar geometry, groups and layer model), D-171 (dots-hyprland typography families), D-185 (Rubik legacy family + Twemoji emoji fallback), D-172 (dots-hyprland control center right sidebar, supersedes D-21), D-175 (dots-hyprland slider/switch/quick-toggle/calendar/media/OSD widget parity), D-187 (application appearance parity: adw-gtk3, KDE platform theme, Kvantum, kitty/Konsole/Dolphin configs); all values adopted from dots-hyprland are explicit decisions (D-16)
**Applies to:** every visual surface — common core

## Purpose

The single source of visual truth: tokens (colour, shape, typography, spacing, motion, elevation) and rules that keep the Hyprland decorations, hyprlock, the greeter and every Quickshell surface looking like one system. The design language is derived from dots-hyprland (reference only — [docs/reference/dots-hyprland.md](../reference/dots-hyprland.md)); every adopted value is recorded in this document and backed by an entry in [decisions.md](decisions.md).

## Scope

- Hyprland decorations: gaps, borders, blur, shadows, animations, rounding
- Quickshell: top bar, control center, Wi-Fi / Bluetooth / display / audio menus, app launcher, dock, notification popups + history, OSD, overview, cheatsheet, session screen, media controls, clipboard history UI, wallpaper selector, shell settings UI ([quickshell.md](quickshell.md))
- Greeter ([login.md](login.md)) and hyprlock ([lock-idle.md](lock-idle.md))

Not covered: application content inside windows (apps keep their own internal layout and styling); system-level appearance (dark/light preference, UI font, cursor, icon theme) propagates to GTK and Qt apps (DESIGN-16, D-75).

## Rules

| ID | Requirement |
| --- | --- |
| DESIGN-1 | Every visual surface listed above follows this design system. |
| DESIGN-2 | One token vocabulary: colour, shape/radii, typography, spacing/sizes, motion, elevation. Components consume tokens only — no literal colours, radii, sizes or durations in component code. Implementation: a QML token module inside the `quickshell` stow package as the single code source; Hyprland config mirrors the [Hyprland mapping](#hyprland-mapping). |
| DESIGN-3 | Colour tokens are the Material 3 role set plus layered surface aliases ([Colour](#colour)). |
| DESIGN-4 | Palette is wallpaper-derived (Material You style): changing the wallpaper regenerates the palette and all surfaces update live. Both dark and light themes are generated; **dark is the default**; a toggle exists in the control center ([quickshell.md](quickshell.md), CC-2) and on a keybind ([keybinds.md](keybinds.md)). |
| DESIGN-5 | Semantic roles — error, success, outline — are used for status and separation instead of ad-hoc colours. |
| DESIGN-6 | Surface treatment: blurred translucent panels; when auto-transparency is on, panel opacity follows wallpaper vibrancy; content layers stay near-opaque; Hyprland's blur mirrors the token values. |
| DESIGN-7 | Shape: radii follow the scale in [Shape & rounding](#shape--rounding); squircle rounding power from tokens; every component class maps to a documented radius step. |
| DESIGN-8 | Typography: fixed family roles — Google Sans Flex (main/UI, title, numbers), Space Grotesk (expressive), Readex Pro (reading), JetBrains Mono NF (monospace + nerd icons), Material Symbols Rounded (icons); Rubik stays available as the legacy family and Twemoji as the colour emoji fallback (D-185); sizes and weights from the type scale. |
| DESIGN-9 | Spacing and sizes (bar height, gaps, panel/popup widths, padding) come from the spacing/size tokens. |
| DESIGN-10 | Motion: named curve + duration tokens (expressive spatial, emphasized, standard); components use named motion roles; Hyprland animation leaves mirror the motion tokens; tuned within the device iGPU budget where needed. |
| DESIGN-11 | Elevation: shadow, elevation margin, scrim and dim-inactive tokens used consistently for layered surfaces and focus. |
| DESIGN-12 | Component rules: the dots-hyprland bar is the default (hug: full width, rounded bottom corners, grouped 32 px panels) with float, plain and islands options (D-170, D-324); popups anchor to their bar button; the control center is the dots-hyprland right sidebar (D-172, supersedes D-21); interactive states (rest / hover / active / focus / disabled) follow the state rules. |
| DESIGN-13 | Reference-only rule: any value derived from dots-hyprland or another external reference is recorded in this document and backed by a decision in [decisions.md](decisions.md). Nothing is adopted implicitly. |
| DESIGN-14 | Theme preferences (bar style hug/float/plain/islands, dark/light, transparency, wallpaper, fonts) are changeable in the settings UI (`settings.qml`, a standalone floating window since D-202) without editing files ([quickshell.md](quickshell.md), SETTINGS-1…). |
| DESIGN-15 | Accessibility: text meets readable contrast against its surface, minimum font size 10 px, touch targets sized for the touchscreen (reference 44 px — confirm). |
| DESIGN-16 | System appearance propagates to GTK and Qt applications (D-75, D-187, D-244): dark/light theme, UI font (Google Sans Flex), cursor theme/size and icon theme are written to GTK settings (`adw-gtk3-dark`/`adw-gtk3` + generated `gtk.css`), the generated `kdeglobals` (Darkly widget style, breeze-plus-dark/breeze-plus icons, full Material 3 role colours) read through the KDE platform theme (`QT_QPA_PLATFORMTHEME=kde`, `plasma-integration`) plus the generated KDE colour scheme, Konsole scheme and generated `qt6ct`/`qt5ct` fallback config, Dolphin/Konsole/kitty configs, kitty/fuzzel themes and `xdg-desktop-portal` appearance settings (`org.freedesktop.appearance` color-scheme), and browser/editor flags, so Chrome, Dolphin and other apps follow the shell's dark/light toggle live. App content itself is not styled. |
| DESIGN-17 | Accessibility settings are user-changeable in the shell settings UI and apply live everywhere (shell, Hyprland decorations, greeter, hyprlock, apps): reduce motion (disables/reduces Hyprland animations and shell motion durations), larger text (font-scale multiplier on the type scale), high contrast (increased-contrast colour variant for text/surfaces), larger cursor (cursor size). Settings persist (D-81). |

## Colour

### Palette source (decided — D-18)

- Material You-style palette generated from the current **wallpaper**.
- Both a **dark** and a **light** scheme are generated; dark is the default.
- Changing the wallpaper regenerates the palette; every surface updates live.
- A small curated default wallpaper set is bundled in the repo (D-39); the user's wallpaper directory is configurable.
- Palette generator tool/command is HOW (decided in Phase 7, D-131: `matugen` in the `matugen` stow package writes `~/.cache/quickshell/palette-{dark,light}.json`; the extra container roles are derived in `Tokens.deriveRoles` when absent; wallpaper vibrancy for the auto-transparency formula is computed with Pillow and stored as `vibrancy` in the palette files). Terminal colour roles stay in the same palette so terminals match. D-184 extends this to dots-hyprland parity: nine schemes (auto, content, expressive, fidelity, fruit-salad, monochrome, neutral, rainbow, tonal-spot; auto picks neutral or tonal spot from image colourfulness), an optional `#RRGGBB` accent override, `term0…term15` derived from an ANSI base harmonised toward the palette primary, and generates GTK3/4 CSS, Hyprland colours, fuzzel theme, KDE colours, foot colours + OSC sequences, hyprlock colours and the wallpaper path (scheme/accent/terminal controls in Settings). D-187 adds the kitty theme, Konsole colour scheme and KDE colour scheme file from the same palette.
- No literal colours outside the token module.

### Material 3 roles (decided structure — D-19)

Names follow the reference; concrete values are produced by the palette generator at runtime.

| Group | Roles |
| --- | --- |
| Background / surface | `m3background`, `m3onBackground`, `m3surface`, `m3onSurface`, `m3surfaceDim`, `m3surfaceBright` |
| Surface containers | `m3surfaceContainerLowest`, `m3surfaceContainerLow`, `m3surfaceContainer`, `m3surfaceContainerHigh`, `m3surfaceContainerHighest`, `m3surfaceVariant`, `m3onSurfaceVariant` |
| Inverse | `m3inverseSurface`, `m3inverseOnSurface`, `m3inversePrimary`, `m3surfaceTint` |
| Accent | `m3primary`, `m3onPrimary`, `m3primaryContainer`, `m3onPrimaryContainer`, `m3secondary`, `m3onSecondary`, `m3secondaryContainer`, `m3onSecondaryContainer`, `m3tertiary`, `m3onTertiary`, `m3tertiaryContainer`, `m3onTertiaryContainer` |
| Lines | `m3outline`, `m3outlineVariant` |
| Status | `m3error`, `m3onError`, `m3errorContainer`, `m3onErrorContainer`, `m3success`, `m3onSuccess`, `m3successContainer`, `m3onSuccessContainer` |
| Shades | `m3shadow`, `m3scrim` |
| Terminal | `term0`…`term15` |

### Layered surface aliases (decided — D-19)

| Layer | Aliases | Use |
| --- | --- | --- |
| Layer 0 | `colLayer0`, `colOnLayer0`, `colLayer0Hover`, `colLayer0Active`, `colLayer0Border` | Base background surface (bar, panel backgrounds) |
| Layer 1 | `colLayer1`, `colOnLayer1`, `colLayer1Hover`, `colLayer1Active`, `colLayer1Border` | Cards, nested containers on layer 0 |
| Layer 2 | `colLayer2`, `colOnLayer2`, `colLayer2Hover`, `colLayer2Active`, `colLayer2Border` | Further nesting (dialogs, selected rows) |
| Semantic | `colSubtext`, `colOutline`, `colOutlineVariant`, `colError`, `colErrorHover`, `colErrorActive`, `colOnError`, `colErrorContainer`, `colErrorContainerHover`, `colErrorContainerActive`, `colOnErrorContainer`, `colScrim`, `colShadow`, `colTooltip`, `colOnTooltip` | De-emphasised text, lines, status, overlays, tooltips |

### State mixes and transparency (D-48)

| Rule | Value |
| --- | --- |
| Hover on a layer | `mix(layer, onLayer, 0.90)` with content transparency |
| Active / pressed on a layer | `mix(layer, onLayer, 0.80)` with content transparency |
| Layer border | `mix(outlineVariant, layer, 0.40)` |
| Layer 0 tint | `mix(background, primary, 1.00)` — optional extra tint off by default |
| Tooltip | `inverseSurface` / `inverseOnSurface` |
| Scrim | `scrim` colour at 50 % transparency |
| Shadow colour | `shadow` colour at 70 % transparency |
| Content opacity | 0.90 (near-opaque content over the blurred background) |
| Auto background transparency | `clamp(0.5768·v² − 0.759·v + 0.2896, 0, 0.22) − (light ? 0.12 : 0)`, where `v` = wallpaper vibrancy `(hslSaturation + hslLightness)/2` |
| Light theme adjustment | auto background transparency reduced by 0.12 |

The auto-transparency **concept** is decided (D-22); the formula is decided (D-48).
It can be replaced by a manual amount of 0–100% in Settings → Quick (D-320).

## Shape & rounding

Decided: proportions of the dots-hyprland scale (D-23). Values in px.

| Step | Value | Typical use (decided — D-23) |
| --- | --- | --- |
| unsharpen | 2 | hairline adjustments |
| unsharpenMore | 6 | small chips |
| verySmall | 8 | checkboxes, tiny chips |
| small | 12 | buttons, inputs, list rows |
| normal | 17 | cards, menus, popups |
| large | 23 | panels (control center, side panels), screen corners |
| veryLarge | 30 | large dialogs |
| full | 9999 | pills (bar, switches, slider tracks/handles) |
| window | 18 | Hyprland window rounding |
| squircle power | 2.5 | Hyprland `rounding_power` |

## Typography

### Families (decided — D-24, D-171, D-185)

| Role | Family | Use |
| --- | --- | --- |
| main / UI | **Google Sans Flex** | general interface text |
| title | **Google Sans Flex** | headings, titles |
| expressive | **Space Grotesk** | expressive display text (clock, widgets) |
| monospace | **JetBrains Mono NF** | code, terminal, technical readouts |
| numbers | **Google Sans Flex** | clock, stats, percentages, counters |
| nerd icons | **JetBrains Mono NF** | nerd-font glyphs |
| material icons | **Material Symbols Rounded** | UI icons |
| reading | **Readex Pro** (D-40, D-171) | long-form text |
| legacy | **Rubik** (D-185) | legacy fallback family (dots-hyprland ships `ttf-rubik-vf`) |
| emoji | **Twemoji** (D-185) | colour emoji fallback for the generic families (`75-twemoji.conf`) |

> These are the dots-hyprland `ii` appearance defaults (`Config.qml`
> `appearance.fonts`: main/numbers/title Google Sans Flex, reading Readex Pro,
> expressive Space Grotesk, monospace/nerd JetBrains Mono NF). D-171 replaced
> the earlier Rubik main/reading fonts (D-24, D-40) so every surface matches the
> reference; variable axes stay main `wght 450 wdth 100`, numbers `wght 450`,
> title `wght 550`. D-185 restores Rubik as the legacy fallback and adds the
> Twemoji emoji fallback, completing dots-hyprland typography parity.

### Icon set (D-186)

UI glyphs are **Material Symbols Rounded** (`shared/Icon.qml`,
`Tokens.fontIcon`). The shell also bundles the dots-hyprland SVG icon set
inside its config root (`shell/assets/icons/`): 232 `fluent/` SVG entries
(Microsoft Fluent UI System Icons, MIT) and 25 distro/brand `*-symbolic.svg`
logos (Arch logo by default). `shared/BundledIcon.qml` renders one tinted to
the current content colour; `shared/Icons.qml` resolves names, reads the distro
logo from `/etc/os-release` and ports the dots fluent name mapping
(`fluentFromMaterial`, `guessIconForName`). The bar's left logo button shows
the distro logo; `ShellSettings.topLeftIcon` selects `distro` or another
bundled logo (`spark`, `arch`, `cachyos`, `fedora`, `nixos`, …).

### Type scale (D-46)

| Name | Size (px) |
| --- | --- |
| smallest | 10 |
| smaller | 12 |
| smallie | 13 |
| small | 15 |
| normal | 16 |
| large | 17 |
| larger | 19 |
| huge | 22 |
| title | 22–23 |

Variable weights: main `wght 450 wdth 100` · numbers `wght 450` · title `wght 550`.

## Spacing & sizes (D-46)

| Token | Value |
| --- | --- |
| Bar height (surface) | 40 px; hug/plain window = 40 + 23 screen rounding; float/islands content = 50 (surface inset 5) + 23 screen rounding |
| Bar float outer gap | 5 px (dots `hyprlandGapsOut`) |
| Bar float radius / border | 18 px (window rounding) / 1 px `colLayer0Border` |
| Bar hug bottom corner rounding | 23 px (`screenRounding`, drawn with `RoundCorner`) |
| Bar group panel | 32 px background (40 px item, inset 4 top/bottom), radius 12 (small), padding 5, item gap 4; media + resources group 360 px (min 200; ring width only without media, D-310), clock group padding 12 (D-309) |
| Bar modules | logo 29.5 px (5 padding + 19.5 icon, bundled distro/brand logo via `topLeftIcon` — D-186); active window 12 px app id / 15 px title column spacing −4, max width 400 px (D-309), indent 10, edge margin 23; workspaces 10 × 26 px slots, active pill 22 px, app icon 18 px, dot 4.7 px; resource/media rings 20 px, 2 px line, 16 px icon, 15 px number, gaps 2 / 6; media/text gap 4; clock 17 px • 15 px gap 4; util buttons 26 px, 17 px icon, gap 4; battery 30 × 18 px, 13 px text; indicators 19 px, gap 15, no background or hover effect (D-309); tray 20 px, gap 15; scroll hints 14 px |
| Tiled window inner gap | 4 px |
| Workspace gap | 50 px |
| Border width | 1 px |
| Window rounding | 18 px |
| Screen rounding | 23 px |
| Elevation margin | 10 px |
| Shadow | range 20, offset (0, 2), render power 4, colour `#00000020` |
| Dim inactive | strength 0.05 (special 0.2) |
| FAB shadow radius | 5 px (hovered 7 px) |
| Notification popup width | 410 px |
| OSD width | 180 px |
| Media controls panel | 440 × 160 px |
| Search field (launcher) | 360 px (collapsed 210 px) |
| Sidebar width | 460 px (extended 750 px) |
| Control center sidebar (D-172, D-204, D-308) | Dedicated 460 px right-edge window (`quickshell:sidebarRight`) sliding by itself (D-357) → 445 px layer-0 surface (5 px top/bottom/right margin, 10 px elevation margin left), full height, radius 28 px, 1 px `colLayer0Border`, elevation shadow (blur 0.9 × elevationMargin, offset (0, 1), spread 1, `colShadow`), blurred behind; 10 px padding, 8 px gaps, cards on layer 1 radius 20 px |
| Control center modules (D-172, D-175, D-308) | pressed buttons go to a 10 px radius, selected ones to 16 px, connected inner corners 6 px with 2 px gaps; system row 48 px (uptime pill + 51 px wide buttons, 4 px gap, the pressed one 12 px wider); sliders 40 px track radius 14, 50 px handle 4 px (2 pressed), 22 px icon at the start; brightness is the hybrid brightness/gamma slider (upper 70 % backlight, lower 30 % hyprsunset gamma 25…100, `wb_twilight` at 30 %); quick toggles 56 px rows, 4 columns default (configurable 1–8, D-224), 6 px gap, no side padding, 60 px leading part on split buttons, grid directly on layer 0; power profiles 40 px connected group; media card 160 px, secondary container, 28 px radius, 104 px cookie cover (no session buttons since D-182 — the power button opens the session screen) |
| Date and time panel (D-311, D-317) | 40 px connected tabs; calendar 28 px date, 36 px month row, 24 px weekday row, 40 px day cells, 4 px row gap, weekends tertiary; notification rows layer 3, outer radius 16, inner 4, status buttons 64 × 36 px |
| Shared Material 3 widgets (D-175) | dots `StyledSlider` port: configurations XS 12 / S 18 / M 30 / L 42 / XL 72 (radii 6/9/12/21), handle height 33/33/39, handle 3 px (1.5 pressed), 4 px side margins, split fill/track with 2 px unsharpen inner corners, stop dots 3 px, tooltip 10 × 5 px; dots `StyledSwitch` 39 × 24 track (1.5 px border, 18 checked / 12 unchecked / 21 pressed thumb); media progress bar 4 px with 4 px gap + 4 px stop dot and 44 px play/pause (primary rounded square playing, secondary-container pill paused, 22 px filled icon) |
| Settings interaction (D-193) | dots `RippleButton`/`GroupButton`/`StyledToolTip` parity: radial-gradient ripple (1200 ms grow, 2 × fade) clipped to the control's corner radii (per-corner radii for segmented chips and spin-box indicators), hover and pressed/active state colours from the layer/primary/secondary-container tokens, animated segment radii (350 ms), and in-window tooltips (inverse-surface `colTooltip`/`colOnTooltip`, 10 × 5 px padding, 8 px radius, 320 px max width, grow-in) on buttons, switches, chips, spin boxes, rows, `ConfigSubsection` info icons |
| Settings window (D-316) | Material 3 Expressive: rows joined in groups (20 px outer, 6 px inner corners, 2 px gap, 64 px minimum height), 52 × 32 switches with a check mark, connected choice buttons and −/+ steppers (44 px) that morph when pressed, 32 px sliders with a 44 px handle, 64 px Material shape behind each page icon. Window, card, row and field colours are the `colSettings*` tokens; explanations are visible text, not tooltips. Dropdown fields have a hover tint and ripple, text fields a 1 px hover outline. Dropdown menus (D-345): `surfaceContainerHighest`, 17 px radius, shadow, no border, 44 px rows (12 px radius), the selected one in secondary container with a check mark; filter box only for long lists |
| OSD pill (D-175) | dots `OsdValueIndicator`: 180 px layer-0 pill (radius full) inside a 10 px elevation margin, 48 px tall, 30 px icon box (20 px symbol + 10 px scale and 180° rotation for brightness), name + value row, dots progress bar, bottom margin 40 + 10 px |
| Session screen (D-181) | full-screen layer-0 overlay at 95 % dark / 88 % light alpha (dots `transparentize(background, 0.05 / 0.12)`); 120 px action tiles in a 4-column grid with 15 px gaps, radius 30 → circle when focused/hovered, secondary-container → primary, 45 px symbols; title 22 px, 16 px arrow-key hint; tooltip-styled subtitle pill (10 px vertical / 15 px horizontal padding, radius 17); package-manager/download warnings as error-container pills |
| Dialogs (D-335) | 400 px wide (lists up to 620), 28 px radius, 24 px padding, at least 24 px to the surface edge, over `colScrim50`; confirm badge 64 px; buttons 44 px, in a confirm dialog 48 px; see [Dialogs](#dialogs-d-335) |
| Lock screen designs (D-336) | sizes for 1920 × 1080, scaled with the screen (controls not below 70 %); Horizon: clock `wght 640 wdth 112 ROND 100`, 88 px password pill and connected power buttons, 72 px margin; Cookie window: 960 px 12-lobe cookie that turns by one lobe each minute, clock `wght 720 wdth 118 ROND 100`, 144 px password field with 60 px shapes; text on a picture uses the light or dark `onPrimaryContainer` by the brightness of the picture |
| Wallpaper selector | 1200 × 690 px (item margin 8, padding 6) |
| Files window (D-300) | 8 px padding, 56 px header, 208 px navigation (56 px rail below 900 px) with 44 px pill rows, `surfaceContainerLow` cards radius 17, 272 px details pane (window ≥ 980 px), 56 px floating `primaryContainer` toolbar, grid art 56/72/96/128 px in cells of at least 104/120/144/176 px, list rows 36/44/52/60 px with 2 px gaps (radius 6, 17 at the ends and when selected), segmented menus 250 px wide with 38 px rows and 3 px group gaps |

## Shared widget library (D-219)

The shared QML widget library lives in
`common/config/quickshell/.config/quickshell/shell/shared/` (inside each config
root because QML imports stay inside it — D-121) and implements every
dots-hyprland `modules/common/widgets` widget as an own-code port (D-17, D-219).
Components consume only `Theme.c.*` / `Tokens.*`:

- **Primitives:** `StyledText` (number-font detection, optional value-change
  animation), `MaterialSymbol` (Material Symbols Rounded, FILL/opsz axes),
  `OptionalMaterialSymbol`, `Circle`, `Pill`, `Box`/`BoxLayout`,
  `StyledRectangle` (layer 0–4), `StateLayer`/`StateOverlay`,
  `PointingHandInteraction`/`PointingHandLinkHover`, `ButtonMouseArea`,
  `DashedBorder`, `WavyLine`, `Revealer`, `FadeLoader`, `ScrollEdgeFade`,
  `RoundCorner`, `MaskMultiEffect`, `Colorizer`, `StyledBlurEffect`,
  `StyledDropShadow`, `StyledRectangularShadow`.
- **Controls:** `RippleButton` (1200 ms grow / 2× fade ripple, hover/active/
  toggled colours, right/middle actions), `RippleButtonWithIcon`, `GroupButton`
  with `ButtonGroup`/`VerticalButtonGroup`/`FlowButtonGroup`,
  `SelectionGroupButton`, `DialogButton`, `DialogListItem`, `MenuButton`,
  `FloatingActionButton`, `ToolbarButton`/`IconToolbarButton`/
  `IconAndTextToolbarButton`/`VibrantToolbarButton`/`ToolbarPairedFab`,
  `StyledSlider` (configurations Wavy/XS/S/M/L/XL, 3 px handle, divider/stop
  dots, drag tooltip), `StyledSwitch`, `StyledSpinBox`, `StyledComboBox`,
  `StyledRadioButton`, `StyledTextInput`/`StyledTextArea`/
  `MaterialTextField`/`MaterialTextArea`, `ToolbarTextField`.
- **Containers and navigation:** `Toolbar`, `ToolbarTabBar`/`ToolbarTabButton`,
  `SecondaryTabBar`/`SecondaryTabButton`, `NavigationRail`/`NavigationRailButton`/
  `NavigationRailExpandButton`/`NavigationRailTabArray`, `ContentPage`/
  `ContentSection`/`ContentSubsection`/`ContentSubsectionLabel`,
  `PagePlaceholder`, `WindowDialog` (D-335), `SelectionDialog`,
  `StyledFlickable`/`StyledListView`/`StyledScrollBar`, `StyledImage`,
  `ThumbnailImage`, `Favicon`, `CliphistImage`, `AddressBar`/`AddressBreadcrumb`,
  `DirectoryIcon`, `AppIcon`, `CustomIcon`, `KeyboardKey`, `CalendarView`/
  `WeekRow`, `LightDarkPreferenceButton`, `FullscreenPolkitWindow`,
  `PopupToolTip`, `StyledToolTip`/`StyledToolTipContent`.
- **Progress and shapes:** `StyledProgressBar` (4 px bar, 4 px gap, 4 px stop
  dot, optional wavy fill), `StyledIndeterminateProgressBar`,
  `CircularProgress`, `ClippedFilledCircularProgress`, `ClippedProgressBar`,
  `MaterialLoadingIndicator`, `Graph`, `WaveVisualizer`, `MaterialShape`
  (35 Material shape presets — approximate Canvas outlines in
  `shared/MaterialShapes.js` because dots' rounded-polygon submodule is not
  vendored), `MaterialCookie`, `SineCookie`,
  `MaterialShapeWrappedMaterialSymbol`.
- **Notifications and widget canvas:** `NotificationGroup`, `NotificationItem`,
  `NotificationListView`, `NotificationAppIcon`, `NotificationActionButton`,
  `NotificationGroupExpandButton` (adapted to our `ShellState.history` entry
  model and decoupled with dismiss/invoke/action signals), `SwipeDismiss` (D-313), `AbstractWidget`,
  `AbstractOverlayWidget`, `WidgetCanvas`.

Screens consume these widgets the same way dots-hyprland does (D-219); the root
copies of `RoundCorner`, `FadeLoader`, `ShapeCookie`, `ShapeSineCookie` and
`RingProgress` were replaced by the shared ones (`MaterialCookie`,
`SineCookie`, `ClippedFilledCircularProgress`).

Both `shell.qml` and `settings.qml` carry dots' pragma block at the top —
`//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic` (plus `QS_NO_RELOAD_POPUP=1` and
`QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000`) — so Qt Quick Controls metrics
match dots (Button padding 6 / horizontalPadding 8, TabButton padding 6,
Slider padding 6) and the D-192/D-198 tokens (`settingsSliderHeight` 48 px,
`horizontalPadding` 8 px) hold; without it Qt falls back to Fusion metrics.
`RippleButton` and `GroupButton` inherit that Basic padding rather than
overriding `padding: 0`.

## Dialogs (D-335)

Every modal dialog uses `shared/WindowDialog.qml` with `DialogButton`s in
`actions`. Do not draw a new frame. The greeter has its own copy of the confirm
type in `greeter/shell.qml`; change both together.

| Type | For | Layout |
| --- | --- | --- |
| Confirm (`centered: true`) | session and power actions, trash, delete | 64 px cookie badge with the icon, centred title and text, two equally wide 48 px buttons: tonal Cancel, filled action |
| Form | name or pattern input, folder, app and picture (D-338) pickers, file conflict, language | 44 px badge beside the title (optional), 44 px buttons at the right: text Cancel, filled action |
| Panel | eye protection, Files settings, Properties | like a form, content in joined groups, one filled Done button; changes apply at once |

- **Text:** the title of a confirm dialog is the question ("Shut down?"), the
  text says what will be lost. The button names the action, never "OK",
  "Confirm" or "Yes".
- **Error colours** (`danger`) only when data can be lost: permanent delete,
  Empty Trash, replacing a file, or a session action while the package manager or
  a download runs. Such a warning is an error-container row inside the dialog.
- **Scrim:** `colScrim50`, never the opaque `colScrim`.
- **Keyboard:** confirm starts on Cancel, a form on its field (`initialFocus`).
  Tab stays inside, Left/Right move between the buttons, Enter and Space
  activate, Esc and a click outside cancel. The focused button has a 2 px ring.
  On close the focus returns to where it was.
- **Motion:** the card grows from 92 % with expressiveFastSpatial while the
  scrim fades in 200 ms; pressed buttons go to 10 px corners. Reduce motion
  applies.
- Content that does not fit scrolls; the title and the buttons stay in place.

## Motion

Decided: expressive, springy motion with bezier curves and 200–650 ms durations, like dots-hyprland (D-25); curves, durations and Hyprland leaf mapping confirmed (D-47).

### Curves (cubic-bezier x1, y1, x2, y2)

| Name | Control points | Duration |
| --- | --- | --- |
| expressiveFastSpatial | 0.42, 1.67, 0.21, 0.90 | 350 ms |
| expressiveDefaultSpatial | 0.38, 1.21, 0.22, 1.00 | 500 ms |
| expressiveSlowSpatial | 0.39, 1.29, 0.35, 0.98 | 650 ms |
| expressiveEffects | 0.34, 0.80, 0.34, 1.00 | 200 ms |
| emphasizedDecel | 0.05, 0.7, 0.1, 1 | — |
| emphasizedAccel | 0.3, 0, 0.8, 0.15 | — |
| standardDecel | 0, 0, 0, 1 | — |
| standard | 0.2, 0, 0, 1 | — |
| menu_decel | 0.1, 1, 0, 1 | — |
| menu_accel | 0.52, 0.03, 0.72, 0.08 | — |
| stall | 1, -0.1, 0.7, 0.85 | — |

### Motion roles (D-47)

| Role | Curve | Duration |
| --- | --- | --- |
| element move (default) | expressiveDefaultSpatial | 500 ms |
| element move small | expressiveFastSpatial | 350 ms |
| element enter | emphasizedDecel | 400 ms |
| element exit | emphasizedAccel | 200 ms |
| element fast (colour, hover) | expressiveEffects | 200 ms |
| element resize | emphasized | 300 ms |
| bar title island resize (D-324) | OutCubic | 150 ms |
| click bounce | expressiveDefaultSpatial (velocity 850) | 400 ms |
| scroll | standardDecel | 200 ms |
| menu open / close | emphasizedDecel | 350 ms |
| dark/light palette transition (D-226) | standard | 300 ms |

## Hyprland mapping

Hyprland decorations mirror the same tokens (DESIGN-2). The Hyprland animation
leaf set and values in `modules/animations.lua` match dots-hyprland
`hyprland/general.lua` (D-203): `windowsIn` popin 80% speed 3 + `fadeIn` speed 3
`emphasizedDecel`, `windowsOut` popin 90% speed 2 + `fadeOut` speed 2
`emphasizedDecel`, `windowsMove` slide, `border`, `layersIn`/`layersOut`,
`fadeLayersIn`/`fadeLayersOut`, `workspaces` slide, `specialWorkspaceIn`/`Out`
slidevert and `zoomFactor` `standardDecel`. Reference values:

| Hyprland setting | Token | Reference value |
| --- | --- | --- |
| `decoration.rounding` | radius.window | 18 |
| `decoration.rounding_power` | shape.squircle | 2.5 |
| `general.gaps_in` / `gaps_out` | spacing.gapsIn / gapsOut | 4 / 5 |
| `general.border_size` | border.width | 1 |
| `general.col.active_border` | colour.borderActive | `outline_variant` at 0x77 alpha (D-36, D-305) |
| `general.col.inactive_border` | colour.borderInactive | `surface_container_low` at 0x33 alpha (D-36, D-305) |
| `window_rule` pinned `border_color` | colour.borderPinned | `primary` at 0xAA focused / 0x77 unfocused (D-305) |
| `misc.background_color` | colour.background | dark `surface` (D-305) |
| `window_rule` `no_blur` / `no_shadow` | — | no blur behind application windows except Settings and Files (D-321); shadows on floating windows only (D-305) |
| `workspace_rule` `special:special` `gaps_out` | — | 30 (D-305) |
| `decoration.blur.enabled` | blur.enabled | true |
| `decoration.blur.xray` | blur.xray | true; false when Settings → Behind panels is Windows (D-319) |
| `decoration.blur.ignore_opacity` | — | false: blur fades with its surface (D-318) |
| `decoration.blur.size` / `passes` | blur.size / passes | 10 / 3; size 1–20 in Settings → Blur amount (D-322) |
| `decoration.blur.brightness` / `noise` | blur.brightness / noise | 1 / 0.05 |
| `decoration.blur.contrast` | blur.contrast | 0.89 |
| `decoration.blur.vibrancy` / `vibrancy_darkness` | blur.vibrancy | 0.5 / 0.5 |
| `decoration.blur.popups` / `popups_ignorealpha` | blur.popups | false / 0.6 |
| `decoration.blur.input_methods` / `input_methods_ignorealpha` | blur.inputMethods | true / 0.8 |
| `decoration.shadow.enabled` / `range` / `offset` / `render_power` / `color` | elevation.shadow | true / 20 / (0, 2) / 4 / `#00000020` |
| `decoration.dim_inactive` / `dim_strength` / `dim_special` | elevation.dim | true / 0.05 / 0.2 |
| `animations.*` leaves | motion.* | windowsIn popin 80 % emphasizedDecel speed 3; windowsOut popin 90 % emphasizedDecel speed 2; windowsMove slide emphasizedDecel speed 3; layersIn popin 93 % emphasizedDecel speed 2.7; layersOut popin 94 % menu_accel speed 2.4; fadeLayersIn menu_decel speed 0.5; fadeLayersOut stall speed 2.7; border emphasizedDecel speed 10; workspaces slide menu_decel speed 7 |
| `layer_rule` (Lua) | layer blur | `modules/rules.lua` (D-172, D-173, D-174, D-204): blur behind `quickshell-bar`, `quickshell-panel` (anchored popup scrim) and `quickshell-dock`, with `ignore_alpha = 0.02` because those windows contain transparent areas (the bar's 23 px hug-corner strip, the panel scrim, the masked dock area); `quickshell:sidebarRight` is a dedicated right-edge window with blur + `ignore_alpha = 0.02` (so the transparent margins/shadow don't blur) plus `no_anim`, because the panels, sidebars, tooltips and launcher animate themselves (D-357) |

## Component rules (decided — D-20, D-21; layout values baseline)

- **Bar**: the dots-hyprland bar is the default (D-170) — a 40 px layer-0 surface, full width with 23 px rounded bottom corners (hug), a 29.5 px logo button, workspaces group and two-line active window on the left, the clock group in the centre with the notification group to its right when needed (D-312), and the tray, media + resources group and status group (util buttons, indicator cluster, battery) on the right (order: D-309; 32 px layer-1 groups). Float (5 px inset, radius 18) and plain (square) are selectable in the shell settings UI (D-20, D-170), and so is islands: no bar surface, each group a 40 px layer-0 pill with 5 px gaps (D-324), or 32 px when compact (D-331), both with circular ends. Float and islands have an optional 1 px border, off by default (D-325). Layer 1/2 are solved overlays at 1 − content transparency over the layer below (dots layer model); hover/active/on-layer colours follow the dots formulas.
- **Popups**: anchored to their bar button (SHELL-2), on the control-center surface: layer 0, 28 px radius, 1 px border, shadow, blurred behind (D-340). The bar tooltips (battery D-178, D-344; network, CPU and memory D-348, D-358) are small versions on the same surface, 10 px from the bar and centred on the indicator: a header card (40 px cookie badge, primary while charging, "Battery" and the state) and joined 36 px rows with icon, label and value. Popups, bar tooltips, the calendar panel and the launcher grow out of their bar item, or the top of the screen, and shrink back into it: 350 ms with a slight overshoot, 220 ms back, with shadow and blur attached (D-357). Network, CPU and memory are pages of one 310 px wide tooltip: it glides to the hovered item in 350 ms (emphasized decelerate), while the new page fades in on top of the old one within 200 ms, moving 12 px, so the rows never look empty (D-358).
- **Control center**: the dots-hyprland `ii` right sidebar (D-172, D-204, supersedes D-21) in Material 3 Expressive shapes (D-308) — a layer-0 surface at the right edge, as tall as its content (D-311) (445 px surface, 5 px top/bottom/right margins, 10 px elevation margin left, 28 px radius, 1 px border, elevation shadow, blurred behind) inside its own 460 px right-edge window that slides by itself (D-357), no header; system row (uptime pill + edit/reload/settings/power buttons), quick sliders card (40 px tracks — brightness is the hybrid backlight/hyprsunset-gamma slider with the `wb_twilight` secondary icon, volume and mic with clickable mute icons), quick-toggle grid directly on layer 0 (56 px toggles with 2/1 column spans, split buttons for toggles with a panel, name + status text, connected power-profile group), media controls card (dismissible) — cards on layer 1, radius 20 px, no session card (D-182: the power button opens the session screen; no battery card: battery details are the bar indicator tooltip, D-178).
- **Wi-Fi and Bluetooth panels** (D-340): 410 px wide, at most 720 px tall, 10 px padding, 8 px gaps. A 68 px header card (48 px cookie badge, 22 px title, state, a gear that opens Settings → Connections (D-341), 52 × 32 switch); a secondary-container card per active connection with connected 44 px Disconnect / Forget buttons; groups of joined rows (20 px outer, 6 px inner corners, 2 px gap) under a 44 px label row; 60 px rows with a 40 px icon circle that turns into a primary 12 px square while the row is open. The password prompt and the actions of saved items open inside the row. Text always sits on `colLayer3Base` or a container colour, never on layer 0, so it stays readable at 100% transparency. Parts: `PanelBody`, `PanelSection`, `PanelRow`, `PanelCard`, `PanelButton`, `PanelNotice`, `PanelEmpty`, `PanelSpinner`.
- **Menus**: standard list rows (small radius, hover/active states), consistent switches and sliders from the shared widget set.
- **Notifications** (D-313, D-314): popup window 410 px wide with 390 px cards on a solid surface container, 20 px radius, shadow, 8 px apart; the notification list in the date and time panel uses the same cards, joined on layer 3. Cookie icon, "App · time" line (12 px), emphasized 16 px title, two body lines while collapsed; 32 px expand pill; connected 36 px action buttons, the first one filled. Critical cards use the error container roles.
- **Date and time panel** (D-311, D-317): control-center surface (28 px radius, 10 px padding, 20 px cards) centred under the bar; tab card (connected Calendar / To Do / Timer buttons above the content) 380 px, notification card 400 px, both 446 px tall.
- **OSD**: bottom-centre, width 180 px, normal radius.
- **Dock**: floating rounded surface, auto-hide motion via motion roles.
- **Launcher**: centred overlay, search field 360 px, layer 0/1 surface with blur, result rows small radius.
- **Greeter and hyprlock**: same tokens, typography and widgets (password field, buttons); background uses the wallpaper/blur treatment.
- **Overview**: rounded workspace cards consistent with panel radii.
- **Session screen (D-181, D-182)**: the dots-hyprland session screen — full-screen layer-0 overlay (95 % dark / 88 % light alpha), centred title + arrow-key hint, a 4-column grid of 120 px action tiles (90 px radius 30, focused/hovered circle in `colPrimary` with a 45 px `colOnPrimary` symbol, otherwise `colSecondaryContainer` with `colOnLayer0`) with 15 px gaps, a tooltip subtitle pill under the grid showing the focused/hovered action, and error-container warning pills below. Destructive actions ask in the shared confirm dialog ([Dialogs](#dialogs-d-335)).

## Consistency rules

1. Components use tokens only — no literal colours, radii, sizes or durations.
2. Shared primitives (button, switch, slider, list row, card, panel, popup) have one implementation reused by all surfaces.
3. Hyprland config mirrors the mapping table; changing a token updates both sides in the same commit.
4. Shell, greeter and hyprlock share the same token module.
5. A new component documents its token usage here before implementation.
6. Device performance limits (iGPU) may only lower effect intensity through the device overlay, never change the design language.

## Acceptance

- Two different surfaces (e.g. bar and control center, greeter vs bar) visibly share palette, radii scale, type and motion feel.
- Changing the wallpaper regenerates the palette and every surface (shell, hyprlock, decorations) updates consistently without a restart.
- Toggling dark/light changes all surfaces consistently.
- Toggling dark/light also updates GTK/Qt apps (Chrome, Dolphin) through the system appearance settings (DESIGN-16).
- Accessibility toggles (reduce motion, larger text, high contrast, larger cursor) change every surface and app live and persist (DESIGN-17).
- Hyprland settings match the mapping table.
- Switching bar style in the settings UI changes between hug, float, plain and islands without editing files.
- Any value adopted from a reference can be traced to a decision in [decisions.md](decisions.md).

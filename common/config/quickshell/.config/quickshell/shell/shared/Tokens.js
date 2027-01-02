.pragma library

// Design tokens — single code source for every Quickshell surface (DESIGN-2,
// DESIGN-3…11, D-18, D-19, D-23…D-25, D-46…D-48, D-112, D-113).
//
// Colour roles follow the Material 3 role set plus the layered surface aliases
// (layer 0/1/2 with on/hover/active/border). The default dark palette is the
// static Material 3 baseline (primary #8FCFD9, D-95); a light counterpart is
// derived with the same roles. Phase 7's wallpaper-derived palette generator
// writes palette-dark.json / palette-light.json; Theme.qml merges those role
// values over the defaults — components only read Theme.c.*, never literals.
//
// Components consume tokens only: no literal colours, radii, sizes or
// durations in component code. The greeter uses the flat default-dark values
// (Tokens.colPrimary etc.) from this same file.

// --- Shape & rounding (D-23) -------------------------------------------------
var radiusUnsharpen = 2
var radiusUnsharpenMore = 6
var radiusVerySmall = 8
var radiusSmall = 12
var radiusNormal = 17
var radiusLarge = 23
var radiusVeryLarge = 30
var radiusFull = 9999
var radiusWindow = 18
var squirclePower = 2.5

// --- Spacing & sizes (D-46, DESIGN-15) --------------------------------------
var gapTiny = 2
var gapSmall = 5
var gapMedium = 10
var gapLarge = 16
var gapHuge = 24

var borderWidth = 1
var elevationMargin = 10
var cardPadding = 28
var cardWidth = 440
var touchTarget = 44
var iconSize = 20
var iconSizeLarge = 24

var popupWidth = 410
var osdWidth = 180
var mediaWidth = 440
var mediaHeight = 160
var searchWidth = 360
var sidebarWidth = 460
var wallpaperSelectorWidth = 1200
var wallpaperSelectorHeight = 690
var wallpaperThumbHeight = 132
var translationWidth = 640
var translationHeight = 420
var listMaxHeight = 320
var recordingPillWidth = 220
// Dots-hyprland content transparency (D-170): layer 1/2 are overlaid at
// 1 - contentTransparency over the layer below when surface transparency is on.
var contentTransparency = 0.90

// --- Dock (DOCK-1…7, D-10, D-41, D-146) -------------------------------------
// Bottom auto-hiding dock on the primary display: 56 px surface (44 px touch
// buttons + 6 px padding), floating 6 px off the bottom edge, a hover strip at
// the screen edge reveals it, and the panel window leaves room above the dock
// for the hover tooltip and the right-click menu.
var dockHeight = 56
var dockOuterGap = 6
var dockPadding = 6
var dockButtonSize = 44
var dockIconSize = 28
var dockTooltipHeight = 26
var dockTooltipGap = 6
var dockHoverStrip = 4
var dockHideDelay = 250
var dockMenuWidth = 220
var dockIndicatorHeight = 4
var dockFocusIndicator = 16
var dockRunningDot = 4
var dockIndicatorMargin = 2
// Two menu rows (touchTarget each) + spacing/padding above the dock.
var dockMenuHeight = touchTarget * 2 + gapTiny + gapSmall * 2
// Headroom the tooltip and the context menu need above the dock (the dock
// window itself spans the screen and is masked, D-157 — this is the vertical
// space above the dock surface the dock layout reserves for its popups).
var dockWindowHeight = dockMenuHeight + dockTooltipGap + dockHeight + dockOuterGap

// --- Typography (D-24, D-46, D-171, D-205) ----------------------------------
var fontMain = "Google Sans Flex"
var fontTitle = "Google Sans Flex"
var fontExpressive = "Space Grotesk"
var fontMono = "JetBrainsMono NF"
var fontNumbers = "Google Sans Flex"
var fontReading = "Readex Pro"
var fontIcon = "Material Symbols Rounded"
// Nerd-font family for symbol keycaps (dots appearance.fonts.iconNerd).
var fontNerd = "JetBrains Mono NF"

// Font settings from the Settings UI (Interface → Fonts, D-205). The shell
// starts with QML_XHR_ALLOW_FILE_READ=1 (shell-start.sh) so this synchronous
// read of ~/.config/quickshell-state/settings.json works at library load;
// changing a font triggers `qs -c shell ipc call shell reload`, which
// re-evaluates this file with the new families.
try {
    var _xhr = new XMLHttpRequest()
    _xhr.open("GET", Qt.resolvedUrl("../../../quickshell-state/settings.json"), false)
    _xhr.send()
    if (_xhr.status === 200 || _xhr.status === 0) {
        var _settings = JSON.parse(_xhr.responseText)
        if (_settings && typeof _settings === "object") {
            if (_settings.fontMainFamily) fontMain = String(_settings.fontMainFamily)
            if (_settings.fontTitleFamily) fontTitle = String(_settings.fontTitleFamily)
            if (_settings.fontExpressiveFamily) fontExpressive = String(_settings.fontExpressiveFamily)
            if (_settings.fontMonospaceFamily) fontMono = String(_settings.fontMonospaceFamily)
            if (_settings.fontNumbersFamily) fontNumbers = String(_settings.fontNumbersFamily)
            if (_settings.fontReadingFamily) fontReading = String(_settings.fontReadingFamily)
            if (_settings.fontIconNerdFamily) fontNerd = String(_settings.fontIconNerdFamily)
        }
    }
} catch (e) {
    // Missing state file or XHR disabled: keep the bundled defaults.
}

var fontSizeSmallest = 10
var fontSizeSmaller = 12
var fontSizeSmallie = 13
var fontSizeSmall = 15
var fontSizeNormal = 16
var fontSizeLarge = 17
var fontSizeLarger = 19
var fontSizeHuge = 22

var weightBody = 450
var weightMedium = 500
var weightTitle = 550
var weightEmphasized = 600
var weightStrong = 700

// Rounded Google Sans Flex axes for the expressive surfaces (D-308).
function roundedAxes(weight) {
    return { "wght": weight, "wdth": 100, "ROND": 100 }
}

// --- Launcher (dots-hyprland ii SearchWidget/SearchBar/SearchItem, D-221) ----
// Metrics ported from dots' overview search widget: result rows in
// a 600 px tall list (10 px top/bottom margin, 2 px row gap), 10 px horizontal
// inset around each row button (10 px horizontal / 6 px vertical padding),
// 35 px system icons, 30 px Material symbols, 23 px action icons in 34 px
// action buttons, 140 px clipboard image preview cap and a 22 px prefix shape
// badge.
var launcherResultsMaxHeight = 600
var launcherItemPadH = 10
var launcherItemPadV = 6
var launcherSystemIconSize = 35
var launcherMaterialIconSize = 30
var launcherActionButtonSize = 34
var launcherActionButtonGap = 4
var launcherActionIconSize = 23
var launcherClipboardImageMaxHeight = 140
// App tiles of the recent apps and the grid (D-351)
var launcherShelfWidth = 800
var launcherTilePad = 8
var launcherTileGap = 8
var launcherGridColumns = 6
var launcherRunningDot = 4
var launcherMenuWidth = 250
var launcherMinAlpha = 0.75
var launcherScrimAlpha = 0.12

// --- Settings overlay (dots-hyprland settings.qml, D-188, D-189) ------------
// Browser-like window metrics from the dots settings window: 1100 x 750
// (minimum 750 x 500), 8 px content padding, a 56 px navigation rail (150 px
// expanded) with 56 px rail buttons, a 24 px icon, a 32 px pill highlight and
// a 56 px FAB, and a rounded surfaceContainerLow content card holding a 600 px
// page column (20 px margins, 30 px section spacing, 100 px bottom padding).
var settingsWidth = 1100
var settingsHeight = 750
var settingsPadding = 8
var settingsRailWidth = 56
var settingsRailExpandedWidth = 150
var settingsRailButtonSize = 56
var settingsRailHighlightHeight = 32
var settingsRailIconSize = 24
var settingsRailLabelSize = 14
var settingsRailGap = 10
var settingsRailWrapperMargin = 5
var settingsRailExpandSize = 40
var settingsRailTabsTopMargin = 25
var settingsRailLabelExtra = 20
var settingsContentRadius = 28
var settingsPageWidth = 600
var settingsPageMargin = 20
var settingsPageSpacing = 30
var settingsPageBottomPadding = 100
var settingsPageSwitchExit = 100
var settingsPageSwitchEnter = 200
var settingsPageSwitchSlide = 20
var settingsSectionSpacing = 6
var settingsSectionContentSpacing = 4
var settingsSectionHeaderSpacing = 6
var settingsSectionIconSize = 23
var settingsSectionTitleSize = fontSizeLarger
var settingsSubsectionSpacing = 2
var settingsSubsectionTopMargin = 4
var settingsRowSpacing = 4
var settingsRowPadding = 8
var settingsChoiceGap = 2
var settingsChoicePadH = 12
var settingsChoicePadV = 8
var settingsChoiceIconSize = fontSizeLarger
var settingsButtonHeight = 35
var settingsButtonPadH = 10
var settingsFabSize = 56
var settingsFabRadius = 16
var settingsFabIconSize = 26
var settingsFabLabelSize = 14
var settingsSpinBoxHeight = 35
var settingsSpinBoxMinWidth = 40
var settingsSpinBoxNumberSize = fontSizeSmall
var settingsSpinBoxIconSize = 20
var settingsSliderLabelWidth = 120
// dots StyledSlider is a Qt Quick Controls Slider: 48 px row height in the
// Basic style (Configuration.XS track, 33 px handle).
var settingsSliderHeight = 48
var settingsTextFieldHeight = 56
var settingsTextFieldRadius = 4
var settingsNoticeRadius = radiusNormal
var settingsNoticePadding = 8
var settingsNoticeSpacing = 8
var settingsNoticeIconSize = fontSizeHuge
// Material 3 Expressive settings window (D-316): joined rows in rounded groups.
var settingsHeaderHeight = 56
var settingsNavWidth = 212
var settingsNavCompactWidth = 88
var settingsNavItemHeight = 52
var settingsNavCompactItemHeight = 66
var settingsNavShapeSize = 40
var settingsSearchWidth = 420
var settingsColumnWidth = 720
var settingsColumnMargin = 24
var settingsColumnBottom = 72
var settingsGroupSpacing = 28
var settingsFoldSpacing = 8
var settingsTitleShapeSize = 64
var settingsTitleSize = 40
var settingsGroupRadius = 20
var settingsGroupInnerRadius = 6
var settingsGroupGap = 2
var settingsItemHeight = 64
var settingsItemPadX = 16
var settingsItemPadY = 10
var settingsItemStackedPadY = 14
var settingsItemGap = 16
var settingsItemIconSize = 24
var settingsControlHeight = 44
var settingsControlInnerRadius = 8
var settingsActionHeight = 48
var settingsFieldRadius = 16
var settingsHeroRadius = 28
var settingsHeroHeight = 200
var settingsTrackWidth = 32
var settingsSwitchWidth = 52
var settingsSwitchHeight = 32
// Inline choices move below the label in rows narrower than this.
var settingsInlineMinWidth = 600

// --- Files window (FILES-2, D-300) ------------------------------------------
// Settings-window anatomy: navigation on the window background, content on one
// borderless surfaceContainerLow card. The grid art and minimum cell widths
// are the four zoom steps of D-265; cells stretch to fill the row.
var filesPadding = settingsPadding
var filesHeaderHeight = settingsFabSize
var filesCardRadius = radiusNormal
var filesCardPadding = 12
var filesNavWidth = 208
var filesNavCompactWidth = settingsRailWidth
var filesNavRowHeight = touchTarget
var filesNavDeviceHeight = 60
var filesNavIconInset = (settingsRailWidth - settingsRailIconSize) / 2
var filesCompactBreakpoint = 900
var filesDetailsBreakpoint = 980
var filesDetailsWidth = 272
var filesDetailsHeroHeight = 160
var filesSearchWidth = 240
var filesSearchWidthActive = 340
var filesViewBarHeight = touchTarget
var filesGridArt = [56, 72, 96, 128]
var filesGridCellWidth = [104, 120, 144, 176]
var filesGridCellPadding = 10
var filesGridLabelHeight = 36
var filesGridCaptionHeight = 16
var filesListRowHeights = [36, 44, 52, 60]
var filesListHeaderHeight = 32
var filesMenuWidth = 250
var filesMenuRowHeight = 38
var filesMenuGroupGap = 3
var filesToolbarClearance = 76 // floating toolbar 56 + margins
var filesProgressWidth = 360
var filesUsageBarHeight = 4

// --- Interaction: ripple, hover tooltips (dots-hyprland RippleButton /
// StyledToolTip, D-193) ------------------------------------------------------
// Ripple grows from the click point over durationRipple (dots RippleButton)
// and fades over 2 x that; tooltips use dots StyledToolTipContent metrics:
// 10 x 5 px padding, smaller font, verysmall (8 px) radius and the
// inverse-surface colTooltip colour.
var tooltipPadH = 10
var tooltipPadV = 5
var tooltipMaxWidth = 320
var tooltipGap = 6
var tooltipFontSize = fontSizeSmaller

// --- Bar (dots-hyprland geometry, D-170) ------------------------------------
// Surface height is always 40 (dots baseBarHeight). "hug" (default): full-width
// surface with 23 px rounded bottom corners (dots screenRounding), no border;
// "float": 5 px inset surface, radius 18, 1 px border; "plain": full-width,
// square; "islands": no surface, each group is a 40 px pill inset like float
// (D-324). The window height adds screenRounding below the surface.
var barHeight = 40
var barOuterGap = 5 // dots hyprlandGapsOut
var barScreenRounding = radiusLarge // 23
var barFloatRadius = radiusWindow // 18
var barStyleHug = "hug"
var barStyleFloat = "float"
var barStylePlain = "plain"
var barStyleIslands = "islands"
var barStyles = [barStyleHug, barStyleFloat, barStylePlain, barStyleIslands]
var barDefaultStyle = barStyleHug
// Bar position (SETTINGS-2, dots-hyprland bar position): top | bottom | left |
// right. Top is the default (BAR-1); left/right use the vertical layout.
var barPositionTop = "top"
var barPositionBottom = "bottom"
var barPositionLeft = "left"
var barPositionRight = "right"
var barDefaultPosition = barPositionTop
// Groups (dots BarGroup): background inset 4 top/bottom (32 high), radius
// small (12), padding 5, item gap 4; the media + resources group is
// 360 wide and may shrink to 200 on narrow displays (D-309).
var barGroupInset = 4
var barGroupPadding = 5
var barGroupGap = 4
var barGroupSideWidth = 360
var barGroupSideMinWidth = 200
var barClockGroupPadding = 12
var barGroupHeight = barHeight - barGroupInset * 2 // 32
// Islands (D-324): the gap equals the outer gap, and the paddings keep round
// items concentric with the pill ends.
var barIslandGap = barOuterGap
var barIslandPadding = 10
var barIslandTextPadding = 16
var barIslandResizeDuration = 150 // title pill width, follows the text (D-324)
var barIslandWorkspacePadding = 7 // (40 - 26 px slot) / 2
var barIslandUtilPadding = 5 // the util buttons add 4 px and the button inset
var barSectionGap = 4
var barSideGap = 5
var barEdgeMargin = radiusLarge // dots screenRounding 23
// Bar page options (SETTINGS-2, D-197): auto-hide edge strip, borderless
// separators and the tray overflow cluster.
var barAutoHideStrip = 2
var barBorderlessSeparatorWidth = 1
var barBorderlessSeparatorInset = barHeight / 3
var barTrayOverflowSize = 24
var barIslandTrayPadding = (barHeight - barTrayOverflowSize) / 2
var barTrayOverflowGap = gapMedium
// Left: logo button (5 px padding + 19.5 px icon = 29.5) and two-line window.
var barLogoPadding = 5
var barLogoIconSize = 19.5
var barLogoSize = barLogoIconSize + barLogoPadding * 2
var barIslandLogoPadding = (barHeight - barLogoSize) / 2
// Compact islands (D-331): the size and padding of a Float group. Items
// without a group there get a padding of their own.
var barCompactLogoPadding = (barGroupHeight - barLogoSize) / 2
var barCompactTrayPadding = (barGroupHeight - barTrayOverflowSize) / 2
var barActiveWindowIndent = 10
var barActiveWindowMaxWidth = 400 // longer titles are elided (D-309)
var barActiveWindowGap = -4 // dots ActiveWindow column spacing
var barActiveWindowAppSize = fontSizeSmaller // 12
var barActiveWindowTitleSize = fontSizeSmall // 15
var barScrollHintSize = 14
// Right: indicator cluster (row + 10 high, 15 px gaps, 19 px icons),
// tray (20 px icons, 15 px gap) with a bullet separator.
var barIndicatorPadY = 5
var barIndicatorGap = 15
var barIndicatorIconSize = fontSizeLarger // 19
var barIslandIconPadding = (barHeight - barIndicatorIconSize) / 2
var barIndicatorDotSize = 8
var barTrayIconSize = 20
var barTrayGap = 15
var barTrayRowGap = 8
var barTrayDesaturation = 0.8
var barTrayTint = 0.1
// Util buttons (26 px circles, 17 px icons, gap 4) and battery bar (30 x 18).
var barUtilSize = 26
var barUtilIconSize = fontSizeLarge // 17
var barUtilGap = 4
var barBatteryWidth = 30
var barBatteryHeight = 18
var barBatteryFontSize = fontSizeSmallie // 13
// Bar tooltips on hover (D-178, D-344, D-348): a smaller Wi-Fi/Bluetooth panel.
var barTooltipBadgeSize = 40
var barTooltipRowHeight = 36
// Network, CPU and memory pages (D-358): same width, so that only the position
// changes. Pages move this far while they crossfade: not more than the
// padding of a row, or the icons would be cut off at the edge.
var barTooltipResourceWidth = 290
var barTooltipLabelWidth = 170
var barTooltipPageShift = 12
// Resources and media rings: 20 px, 2 px line, 16 px icon, 15 px number.
var barResourceSize = 20
var barResourceLineWidth = radiusUnsharpen // 2
var barResourceIconSize = fontSizeNormal // 16
var barResourceNumberSize = fontSizeSmall // 15
// One weight and digits of equal width for every value (D-349).
var barResourceNumberAxes = { "wght": weightMedium, "wdth": 100 }
var barResourceNumberFeatures = { "tnum": 1 }
var barResourceUnitSize = fontSizeSmaller // 12
var barResourceUnitGap = 3
var barResourceGap = 4
var barResourceItemGap = 10
var barResourceMargin = 4
// Network speed arrows (D-347): the glyphs have empty space at their sides, so
// they overlap to fit in the 20 px disc.
var barNetworkArrowOverlap = 9
var barNetworkArrowDimmed = 0.35
var barResourceMemWarn = 0.95
var barResourceCpuWarn = 0.90
var barMediaRingSize = barResourceSize
var barMediaGap = 4
// Clock: time 17, bullet + date 15, gap 4.
var barClockTimeSize = fontSizeLarge // 17
var barClockDateSize = fontSizeSmall // 15
var barClockGap = 4
// Workspaces: 10 slots of 26 px; active pill 22 px; biggest-window app icon
// 18 px (rounded even) or a 4.7 px dot; occupied pill 26 px high.
var barWorkspaceCount = 10
var barWorkspaceWidth = 26
var barWorkspaceActiveMargin = 2
var barWorkspaceActiveSize = barWorkspaceWidth - barWorkspaceActiveMargin * 2
var barWorkspaceIconSize = 18
var barWorkspaceDotSize = 4.68
var barWorkspaceIconColorization = 0.8
var barWorkspaceIconColorizationSoft = 0.5
var barWorkspaceNumberSize = fontSizeSmall
var barWorkspaceNumberShrink = 2
// Strip animations (D-332): the pill's leading edge runs ahead of the trailing
// one; while Super is held the app icons shrink into the slot corner.
var barWorkspaceLeadDuration = 100
var barWorkspaceTrailDuration = 300
var barWorkspaceIconCornerMargin = (barWorkspaceWidth - barWorkspaceIconSize) / 2
var barWorkspaceIconShrunkMargin = -4
var barWorkspaceIconShrunkScale = 0.55 / 0.69
// State layer opacities (workspace hover indicator, button states).
var stateHoverOpacity = 0.08
var statePressOpacity = 0.10
var stateDragOpacity = 0.16

// --- Control center (dots-hyprland ii sidebarRight, D-172) -------------------
// Right-side full-height sidebar: window 460 px anchored to the right edge;
// the surface is inset by the 5 px hyprland gap (top/bottom/right) plus the
// 10 px elevation margin on the left, so 445 px wide with 19 px radius
// (dots screenRounding - hyprlandGapsOut + 1) on layer 0 with a 1 px border.
var controlSidebarGap = gapMedium // 10 (sidebar padding)
var controlSidebarMargin = barOuterGap // 5 (top/bottom/right)
var controlSidebarSurfaceWidth = sidebarWidth - elevationMargin - barOuterGap // 445
var controlSidebarRadius = barScreenRounding - barOuterGap + 1 // 19
// Material 3 Expressive control center (D-308): its own 28 px surface, 20 px
// cards and 8 px gaps; the left sidebar and on-screen keyboard keep the values
// above.
var controlPanelRadius = 28
var controlPanelPadding = gapMedium // 10
var controlPanelGap = 8
var controlCardRadius = 20
var controlCardPadding = 6
// Corner morph shared by every control-center button (MorphButton): round when
// off, squarer when on, tightest while pressed, 6 px where buttons connect.
var controlRadiusOn = 16
var controlRadiusPressed = 10
var controlRadiusInner = 6
var controlConnectedGap = gapTiny // 2
// System row: uptime pill on the left; separate 51 x 48 px buttons on the
// right. The pressed one widens by 12 px and its neighbours give way.
var controlSystemRowHeight = 48
var controlSystemButtonSize = 40 // on-screen keyboard buttons
var controlSystemButtonWidth = 51
var controlSystemButtonGrow = 12
var controlSystemButtonGap = 4
var controlSystemIconSize = 22
var controlUptimePillPadX = 16
var controlUptimeGap = 10
var controlUptimeIconSize = iconSizeLarge // 24
// Quick sliders (D-308): 40 px track, 14 px outer / 4 px inner corners, 4 px
// handle (2 px pressed) with 6 px gaps, 22 px icon at the start of the track.
var controlSliderHandleHeight = 50
var controlSliderHandleWidth = 4
var controlSliderHandlePressedWidth = 2
var controlSliderHandleMargins = 6
var controlSliderTrackRadius = 14
var controlSliderInnerRadius = 4
var controlSliderIconSize = 22
var controlSliderIconMargin = 12
var controlSliderSecondaryIconSize = iconSize // 20
var controlSliderSecondaryIconMargin = 8
var controlSliderIconNearFullMargin = 14
var controlSliderGap = 4
var controlSliderPadH = 12
// Dots VolumeMixerEntry mute button (AUDIO-2/4, D-175): 36 px hit target
// with a 22 px symbol (fontSizeHuge).
var controlVolumeButtonSize = 36
// Dots brightness slider (D-175 — dots QuickSliders): the lower 30 % of the
// track dims with hyprsunset gamma (25…100), the upper 70 % is the backlight.
var controlBrightnessGammaSplit = 0.3
var controlGammaLowerLimit = 25
var controlSecondaryIconLocation = 0.3
// Material 3 slider (dots-hyprland StyledSlider, D-175): configuration = track
// width in px (XS 12, S 18, M 30, L 42, XL 72), 3 px handle (1.5 px pressed),
// 4 px side margins, 2 px divider gaps, 3 px stop-indicator dots.
var sliderConfigWavy = 4
var sliderConfigXS = 12
var sliderConfigS = 18
var sliderConfigM = 30
// Control-center quick sliders (D-308).
var sliderConfigExpressive = 40
var sliderConfigL = 42
var sliderConfigXL = 72
var sliderHandleDefaultWidth = 3
var sliderHandlePressedWidth = 1.5
var sliderHandleMargins = 4
var sliderDividerMargins = 2
var sliderDotSize = 3
var sliderTooltipPadX = 10
var sliderTooltipPadY = 5
// Quick toggles (D-308): 56 px rows on a configurable grid (default 4 columns,
// D-224), 6 px gaps. Toggles that open a panel are split buttons: a 60 px icon
// segment and a label segment. Edit mode adds a 24 px add/remove badge.
var controlToggleColumns = 4
var controlToggleHeight = 56
var controlToggleSpacing = 6
var controlToggleLeadingWidth = 60
var controlToggleLabelPad = 12
var controlToggleWidePad = 18
var controlToggleIconSize = iconSizeLarge // 24
var controlToggleExpandedIconSize = 22 // IconToolbarButton, Files
var controlToggleChevronSize = iconSize // 20
var controlToggleNameSize = 14
var controlToggleStatusSize = fontSizeSmaller // 12
var controlToggleNameWeight = 600
var controlToggleBadgeSize = barIndicatorDotSize // 8
var controlToggleBadgeMargin = 8
var controlToggleEditBadgeSize = 24 // with a 2 px layer-0 outline
// Power profile: 40 px connected button group.
var controlProfileHeight = 40
// Notification card: joined rows (16 px outer / 4 px inner corners) above a
// 36 px status row.
var controlNotificationOuterRadius = 16
var controlNotificationInnerRadius = 4
var controlNotificationStatusHeight = 36
var controlNotificationButtonWidth = 64
var controlNotificationButtonRadiusOn = 12
var controlNotificationButtonRadiusPressed = 8
var controlNotificationIconSize = 20
var controlNotificationEmptyGap = 14
// Notification cards, popups and list alike (D-314): popups 20 px corners and
// 8 px apart; 36 px connected action buttons (44 px wide with an icon), 32 px
// expand pill, two body lines while collapsed. Clear all can be undone for 5 s.
var notificationPopupRadius = controlCardRadius
var notificationPopupGap = controlPanelGap
var notificationActionHeight = 36
var notificationActionPadX = 16
var notificationActionGap = 6
var notificationIconButtonWidth = 44
var notificationExpandHeight = 32
var notificationExpandWidth = 40
var notificationExpandPadX = 8
var notificationBodyLines = 2

// --- Wi-Fi and Bluetooth panels (D-340) --------------------------------------
// The control-center surface (28 px, 10 px padding) with a 68 px header, one
// card per active connection and joined rows with the Settings corners.
var panelMaxHeight = 720
var panelHeaderHeight = 68
var panelBadgeSize = 48
var panelSectionLabelHeight = touchTarget // 44
var panelRowHeight = 60
var panelRowPadX = 12
var panelRowPadY = gapMedium // 10
var panelRowGap = 12
var panelRowIconBox = 40
var panelRowIconRadiusOpen = 12
var panelButtonHeight = touchTarget // 44
var panelSmallButtonHeight = 36
var panelCardPad = 12
var panelEmptyIconSize = 40
var panelEmptyPad = gapHuge // 24
var panelFieldHeight = 52
var panelFieldRadius = 16
var panelSpinnerSize = 32
var notificationUndoTime = 5000
var notificationDisabledOpacity = 0.38
// Media card: tinted 28 px surface, 104 px cookie-shaped cover, 46 px connected
// transport buttons, 32 px dismiss button.
var controlMediaCoverSize = 104
var controlMediaButtonHeight = 46
var controlMediaPlayRadius = 14
var controlMediaButtonGrow = 12
var controlMediaCloseSize = 32
// Dots StyledProgressBar (D-175): 4 px tall bar, 4 px gap before the
// remaining-track pill and a 4 px stop dot at the right end (media, OSD).
var progressBarHeight = 4
var progressBarGap = 4
var progressBarDot = 4
// OSD (dots OsdValueIndicator, D-175): 180 px pill inside a 10 px elevation
// margin, 48 px tall, 30 px icon box with a 20 px symbol that grows by 10 px
// with the level and rotates 180° for brightness; name + value row above a
// dots progress bar; 9 px vertical / 10 px left / 20 px right padding.
var osdHeight = 48
var osdElevationMargin = elevationMargin // 10
var osdPadV = 9
var osdPadLeft = 10
var osdPadRight = 20
var osdIconBox = 30
var osdIconSize = 20
var osdIconScale = 10
var osdContentGap = 10
var osdColumnGap = 5
var osdBottomMargin = barHeight
// Material 3 switch (dots StyledSwitch, D-175): 39 × 24 px track, 1.5 px
// border, 18 px checked / 12 px unchecked / 21 px pressed thumb.
var switchWidth = 39
var switchHeight = 24
var switchBorderWidth = 1.5
var switchThumbChecked = 18
var switchThumbUnchecked = 12
var switchThumbPressed = 21
var switchThumbCheckedMargin = 18
var switchThumbPressedCheckedMargin = 16.5
var switchThumbUncheckedMargin = 6
var switchThumbPressedUncheckedMargin = 1.5
// Calendar (D-308, D-317): 40 px day cells, 4 px row gaps, a 28 px date above
// the 36 px month row and a 24 px weekday row.
var controlCalendarCell = 40
var controlCalendarGap = 4
var controlCalendarHeaderHeight = 36
var controlCalendarWeekdayHeight = 24
var controlCalendarPad = gapMedium // 10
var calendarDateHeight = 44
var calendarDateSize = 28
// Date and time panel (D-311, D-317): tab card (40 px connected tabs above a
// 360 px wide calendar, 10 px padding) and notification card, equally tall.
var dateTimeTabsWidth = 380
var dateTimeNotificationsWidth = 400
var dateTimeTabHeight = 40
var dateTimeCardHeight = 446
// To Do and Timer tabs (dots BottomWidgetGroup, D-227): 20 px To Do add-dialog margins and 40 px
// Pomodoro/Stopwatch digits.
var controlBottomGroupDialogPad = 20
var controlBottomGroupTimerDigitsSize = 40
// On-screen keyboard (dots OnScreenKeyboard / OskKey, D-227): 45 px keys,
// 5 px key/row gaps.
var oskKeySize = 45
var oskKeyGap = gapSmall
// The control-center session card and its `controlCardPad` /
// `controlSessionButtonHeight` / `controlSessionConfirmPad` tokens were
// removed in D-182 — session actions live in the session screen.
// Session screen (Phase 11, D-181 — dots SessionScreen / SessionActionButton):
// full-screen overlay at 95 % dark / 88 % light layer-0 alpha (dots
// transparentize(background, 0.05 / 0.12)), 120 px action tiles in a 4-column
// grid with 15 px gaps and 45 px symbols, a tooltip subtitle pill and
// error-container warning pills (10 px vertical / 15 px horizontal padding).
var sessionOverlayAlphaDark = 0.95
var sessionOverlayAlphaLight = 0.88
var sessionActionSize = 120
var sessionActionIconSize = 45
var sessionGridColumns = 4
var sessionGap = 15
var sessionSubtitlePad = gapMedium // 10
var sessionSubtitlePadX = 15
var sessionWarningGap = gapMedium // 10
// Dialogs (D-335): shared/WindowDialog.qml and DialogButton.qml.
var dialogWidth = 400
var dialogRadius = 28
var dialogPadding = gapHuge // 24
var dialogMargin = gapHuge // 24, least distance to the surface edge
var dialogGap = gapLarge // 16
var dialogClosedScale = 0.92
// The badge of a confirm dialog is 64 px: 32 px icon with 16 px padding.
var dialogIconSize = 32
var dialogIconPad = gapLarge // 16
var dialogButtonHeight = touchTarget // 44
var dialogConfirmButtonHeight = 48
var dialogButtonPad = gapLarge // 16
var dialogButtonGap = 12
var dialogFocusRing = 2
var dialogFocusGap = 2

// Dots StyledSlider geometry helpers (D-175): track radius and handle height
// derived from the configuration (track width), matching dots Appearance.
function sliderTrackRadius(config) {
    if (config >= sliderConfigXL)
        return 21
    if (config >= sliderConfigL)
        return 12
    if (config === sliderConfigExpressive)
        return controlSliderTrackRadius
    if (config >= sliderConfigM)
        return 9
    if (config >= sliderConfigS)
        return 6
    return config / 2
}

function sliderHandleHeight(config) {
    if (config === sliderConfigWavy)
        return 24
    return Math.max(33, config + 9)
}

function barIsFloat(style) {
    return style === "float"
}

function barIsIslands(style) {
    return style === barStyleIslands
}

// Styles that keep the outer gap to the screen edges.
function barIsInset(style) {
    return barIsFloat(style) || barIsIslands(style)
}

// Movement by `distance` towards the bar: { x, y }.
function barTravel(position, distance) {
    return {
        x: barIsRight(position) ? distance : position === barPositionLeft ? -distance : 0,
        y: barIsBottom(position) ? distance : position === barPositionTop ? -distance : 0
    }
}

function barIsVertical(position) {
    return position === barPositionLeft || position === barPositionRight
}

function barIsBottom(position) {
    return position === barPositionBottom
}

function barIsRight(position) {
    return position === barPositionRight
}

// Surface or pill thickness. compact is ShellState.barCompact (D-331).
function barThickness(compact) {
    return compact ? barGroupHeight : barHeight
}

// Thickness with the outer gap on both sides: 50 float/islands, 42 compact.
function barContentHeight(style, compact) {
    return barThickness(compact) + barSurfaceTop(style) * 2
}

function barSurfaceTop(style) {
    return barIsInset(style) ? barOuterGap : 0
}

// Exclusive zone (screen edge to the bottom of the surface): 40 hug/plain,
// 45 float/islands (dots baseBarHeight + hyprlandGapsOut for float), 37 compact
// islands.
function barExclusiveZone(style, compact) {
    return barThickness(compact) + (barIsInset(style) ? barOuterGap : 0)
}

// Layer-surface window height: surface height + dots screenRounding below it.
function barWindowHeight(style, compact) {
    return barContentHeight(style, compact) + barScreenRounding
}

// --- Motion (D-25, D-47) -----------------------------------------------------
var durationExit = 200
var durationEffects = 200
// Surfaces that grow out of a point and shrink back into it (SurfaceMotion,
// D-357). Larger ones change their size less, so the edges move alike.
var durationSurfaceExit = 220
var tooltipClosedScale = 0.8
var panelClosedScale = 0.88
var launcherClosedScale = 0.92
var panelTravel = 12
// One pixel stays inside the window: Hyprland blurs all of it when the blur
// region lies outside.
var sidebarTravel = sidebarWidth - elevationMargin - 1
var launcherTravel = 32
var durationMenu = 350
var durationFastSpatial = 350
var durationEnter = 400
var durationResize = 300
var durationClickBounce = 400
var durationDefaultSpatial = 500
var durationSlowSpatial = 650
// Dark/light theme colour interpolation (D-226): Theme.rebuild(true) drives
// the whole palette from one colour to the other over this duration.
var durationThemeTransition = 300
// Dark/light theme colour interpolation (D-226): Theme.rebuild(true) drives
// the whole palette from one colour to the other over this duration.
var durationThemeTransition = 300
// Dots RippleButton.rippleDuration (D-193)
var durationRipple = 1200

// Curves (cubic-bezier control points); QML uses matching Easing curves where a
// numeric Easing.Bezier curve is available, named motion roles below.
// D-220: Qt's Easing.BezierSpline needs the full point list ending in the
// endpoint pair (1, 1) — a 4-value array is silently treated as Linear. These
// mirror dots-hyprland Appearance.animationCurves value for value.
var curveExpressiveFastSpatial = [0.42, 1.67, 0.21, 0.90, 1, 1]
var curveExpressiveDefaultSpatial = [0.38, 1.21, 0.22, 1.00, 1, 1]
var curveExpressiveSlowSpatial = [0.39, 1.29, 0.35, 0.98, 1, 1]
var curveExpressiveEffects = [0.34, 0.80, 0.34, 1.00, 1, 1]
var curveEmphasized = [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82, 0.25, 1, 1, 1]
var curveEmphasizedFirstHalf = [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82]
var curveEmphasizedLastHalf = [5 / 24, 0.82, 0.25, 1, 1, 1]
var curveEmphasizedDecel = [0.05, 0.7, 0.1, 1, 1, 1]
var curveEmphasizedAccel = [0.3, 0, 0.8, 0.15, 1, 1]
var curveStandardDecel = [0, 0, 0, 1, 1, 1]
var curveStandard = [0.2, 0, 0, 1, 1, 1]
var curveStandardAccel = [0.3, 0, 1, 1, 1, 1]
var curveMenuDecel = [0.1, 1, 0, 1, 1, 1]
var curveMenuAccel = [0.52, 0.03, 0.72, 0.08, 1, 1]
var curveStall = [1, -0.1, 0.7, 0.85, 1, 1]

// Named motion roles (D-47)
var motionDefault = { curve: "expressiveDefaultSpatial", duration: 500 }
var motionSmall = { curve: "expressiveFastSpatial", duration: 350 }
var motionEnter = { curve: "emphasizedDecel", duration: 400 }
var motionExit = { curve: "emphasizedAccel", duration: 200 }
var motionFast = { curve: "expressiveEffects", duration: 200 }
var motionResize = { curve: "emphasized", duration: 300 }
var motionMenu = { curve: "emphasizedDecel", duration: 350 }

// --- Colour helpers (D-48) ---------------------------------------------------

function parseHex(hex) {
    var h = String(hex || "").replace("#", "")
    var a = 255
    if (h.length === 8) {
        a = parseInt(h.substring(0, 2), 16)
        h = h.substring(2)
    }
    if (h.length !== 6)
        return { r: 0, g: 0, b: 0, a: a }
    return {
        r: parseInt(h.substring(0, 2), 16),
        g: parseInt(h.substring(2, 4), 16),
        b: parseInt(h.substring(4, 6), 16),
        a: a
    }
}

function hex2(n) {
    var s = Math.round(Math.max(0, Math.min(255, n))).toString(16)
    return s.length < 2 ? "0" + s : s
}

function toHex(rgb, alpha) {
    var a = alpha === undefined ? (rgb.a === undefined ? 255 : rgb.a) : alpha
    var prefix = a >= 255 ? "" : hex2(a)
    return "#" + prefix + hex2(rgb.r) + hex2(rgb.g) + hex2(rgb.b)
}

// mix(a, b, ratio) — ratio is the share of a (D-48: hover = mix(layer, onLayer,
// 0.90), active = mix(layer, onLayer, 0.80), layer border = mix(outlineVariant,
// layer, 0.40)).
function mix(a, b, ratio) {
    var x = parseHex(a)
    var y = parseHex(b)
    var r = ratio
    return toHex({
        r: x.r * r + y.r * (1 - r),
        g: x.g * r + y.g * (1 - r),
        b: x.b * r + y.b * (1 - r),
        a: x.a * r + y.a * (1 - r)
    }, Math.round(x.a * r + y.a * (1 - r)))
}

function withAlpha(color, alpha) {
    var c = parseHex(color)
    return toHex(c, Math.round(Math.max(0, Math.min(1, alpha)) * 255))
}

// lerpColor(a, b, t) — linear RGBA interpolation between two hex colours
// (D-226 theme transition).
function lerpColor(a, b, t) {
    var x = parseHex(a)
    var y = parseHex(b)
    var u = Math.max(0, Math.min(1, t))
    return toHex({
        r: x.r + (y.r - x.r) * u,
        g: x.g + (y.g - x.g) * u,
        b: x.b + (y.b - x.b) * u,
        a: x.a + (y.a - x.a) * u
    }, Math.round(x.a + (y.a - x.a) * u))
}

// lerpPalette(from, to, t) — a palette object whose colour tokens are
// interpolated between two palettes (D-226). Non-colour tokens (dark,
// backgroundTransparency) are taken from `to` or interpolated when numeric.
function lerpPalette(from, to, t) {
    var out = {}
    for (var k in to) {
        var v = to[k]
        if (typeof v === "string" && v.charAt(0) === "#"
            && from && typeof from[k] === "string" && from[k].charAt(0) === "#") {
            out[k] = lerpColor(from[k], v, t)
        } else if (typeof v === "number" && from && typeof from[k] === "number") {
            out[k] = from[k] + (v - from[k]) * Math.max(0, Math.min(1, t))
        } else {
            out[k] = v
        }
    }
    return out
}

// lerpColor(a, b, t) — linear RGBA interpolation between two hex colours
// (D-226 theme transition).
function lerpColor(a, b, t) {
    var x = parseHex(a)
    var y = parseHex(b)
    var u = Math.max(0, Math.min(1, t))
    return toHex({
        r: x.r + (y.r - x.r) * u,
        g: x.g + (y.g - x.g) * u,
        b: x.b + (y.b - x.b) * u,
        a: x.a + (y.a - x.a) * u
    }, Math.round(x.a + (y.a - x.a) * u))
}

// lerpPalette(from, to, t) — a palette object whose colour tokens are
// interpolated between two palettes (D-226). Non-colour tokens (dark,
// backgroundTransparency) are taken from `to` or interpolated when numeric.
function lerpPalette(from, to, t) {
    var out = {}
    for (var k in to) {
        var v = to[k]
        if (typeof v === "string" && v.charAt(0) === "#"
            && from && typeof from[k] === "string" && from[k].charAt(0) === "#") {
            out[k] = lerpColor(from[k], v, t)
        } else if (typeof v === "number" && from && typeof from[k] === "number") {
            out[k] = from[k] + (v - from[k]) * Math.max(0, Math.min(1, t))
        } else {
            out[k] = v
        }
    }
    return out
}

// withLightness(color, lightness) — recolour keeping hue/saturation with a new
// HSL lightness (0..1); dots ColorUtils.colorWithLightness, used by the
// background widgets to pick readable text over the wallpaper (D-201).
function withLightness(color, lightness) {
    var c = parseHex(color)
    var r = c.r / 255
    var g = c.g / 255
    var b = c.b / 255
    var max = Math.max(r, g, b)
    var min = Math.min(r, g, b)
    var h = 0
    var s = 0
    var l = (max + min) / 2
    if (max !== min) {
        var d = max - min
        s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
        if (max === r) h = (g - b) / d + (g < b ? 6 : 0)
        else if (max === g) h = (b - r) / d + 2
        else h = (r - g) / d + 4
        h /= 6
    }
    l = Math.max(0, Math.min(1, lightness))
    function hue2rgb(p, q, t) {
        if (t < 0) t += 1
        if (t > 1) t -= 1
        if (t < 1 / 6) return p + (q - p) * 6 * t
        if (t < 1 / 2) return q
        if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6
        return p
    }
    var rr, gg, bb
    if (s === 0) {
        rr = gg = bb = l
    } else {
        var q = l < 0.5 ? l * (1 + s) : l + s - l * s
        var p = 2 * l - q
        rr = hue2rgb(p, q, h + 1 / 3)
        gg = hue2rgb(p, q, h)
        bb = hue2rgb(p, q, h - 1 / 3)
    }
    return toHex({ r: Math.round(rr * 255), g: Math.round(gg * 255), b: Math.round(bb * 255), a: c.a }, c.a)
}

// solveOverlayColor(base, target, opacity) — the colour that, painted with
// `opacity` over `base`, produces `target` (dots ColorUtils helper, D-170).
function solveOverlayColor(base, target, opacity) {
    var bc = parseHex(base)
    var tc = parseHex(target)
    var a = Math.max(0, Math.min(1, opacity))
    if (a <= 0.0001)
        return withAlpha(target, 0)
    var inv = 1 - a
    function clamp01(v) {
        return Math.max(0, Math.min(1, v / 255))
    }
    return toHex({
        r: Math.round(clamp01((tc.r - bc.r * inv) / a) * 255),
        g: Math.round(clamp01((tc.g - bc.g * inv) / a) * 255),
        b: Math.round(clamp01((tc.b - bc.b * inv) / a) * 255),
        a: Math.round(a * 255)
    })
}

// Auto background transparency (D-48): clamp(0.5768·v² − 0.759·v + 0.2896, 0,
// 0.22) − (light ? 0.12 : 0), v = wallpaper vibrancy (hslSat + hslLight)/2.
function autoBackgroundTransparency(vibrancy, light) {
    var v = Math.max(0, Math.min(1, vibrancy))
    var t = 0.5768 * v * v - 0.759 * v + 0.2896
    if (t < 0)
        t = 0
    if (t > 0.22)
        t = 0.22
    if (light)
        t = Math.max(0, t - 0.12)
    return t
}

// Manual background transparency (D-320). Blurred surfaces keep at least
// minBlurredAlpha, also at 100%: it must stay above the ignore_alpha 0.02 of
// the Hyprland layer rules, or they lose their blur.
var maxBackgroundTransparency = 1
var minBlurredAlpha = 0.03
var maxWindowAlpha = 254 / 255
var defaultBackgroundTransparency = 0.25

// --- Material 3 role sets (D-19) ---------------------------------------------

var darkRoles = {
    background: "#101416",
    onBackground: "#E0E3E5",
    surface: "#101416",
    onSurface: "#E0E3E5",
    surfaceDim: "#101416",
    surfaceBright: "#363A3C",
    surfaceContainerLowest: "#0B0F11",
    surfaceContainerLow: "#181C1E",
    surfaceContainer: "#1C2022",
    surfaceContainerHigh: "#262A2C",
    surfaceContainerHighest: "#313537",
    surfaceVariant: "#3F484A",
    onSurfaceVariant: "#BFC8CA",

    inverseSurface: "#E0E3E5",
    inverseOnSurface: "#2D3133",
    inversePrimary: "#4A6267",
    surfaceTint: "#8FCFD9",

    primary: "#8FCFD9",
    onPrimary: "#00363D",
    primaryContainer: "#234D54",
    onPrimaryContainer: "#ABEBF5",

    secondary: "#B1CBD0",
    onSecondary: "#1C3438",
    secondaryContainer: "#334B4F",
    onSecondaryContainer: "#CCE7EC",

    tertiary: "#B6C4EB",
    onTertiary: "#212E4D",
    tertiaryContainer: "#384563",
    onTertiaryContainer: "#D9E2FF",

    error: "#FFB4AB",
    onError: "#690005",
    errorContainer: "#93000A",
    onErrorContainer: "#FFDAD6",

    success: "#8FD99F",
    onSuccess: "#00390F",
    successContainer: "#0F5226",
    onSuccessContainer: "#ABF2B8",

    outline: "#8A9294",
    outlineVariant: "#3F484A",
    shadow: "#000000",
    scrim: "#000000"
}

var lightRoles = {
    background: "#F6FAFB",
    onBackground: "#171D1E",
    surface: "#F6FAFB",
    onSurface: "#171D1E",
    surfaceDim: "#D7DBDC",
    surfaceBright: "#F6FAFB",
    surfaceContainerLowest: "#FFFFFF",
    surfaceContainerLow: "#F0F4F5",
    surfaceContainer: "#EAEEEF",
    surfaceContainerHigh: "#E4E9EA",
    surfaceContainerHighest: "#DFE3E4",
    surfaceVariant: "#DBE4E6",
    onSurfaceVariant: "#3F484A",

    inverseSurface: "#2B3132",
    inverseOnSurface: "#ECF2F3",
    inversePrimary: "#8FCFD9",
    surfaceTint: "#316471",

    primary: "#316471",
    onPrimary: "#FFFFFF",
    primaryContainer: "#B8EAF7",
    onPrimaryContainer: "#001F25",

    secondary: "#4B6367",
    onSecondary: "#FFFFFF",
    secondaryContainer: "#CEE7EB",
    onSecondaryContainer: "#061F23",

    tertiary: "#57657F",
    onTertiary: "#FFFFFF",
    tertiaryContainer: "#DAE2FF",
    onTertiaryContainer: "#131C31",

    error: "#BA1A1A",
    onError: "#FFFFFF",
    errorContainer: "#FFDAD6",
    onErrorContainer: "#410002",

    success: "#3A6B45",
    onSuccess: "#FFFFFF",
    successContainer: "#BCF0C4",
    onSuccessContainer: "#002109",

    outline: "#6F797B",
    outlineVariant: "#BFC8CA",
    shadow: "#000000",
    scrim: "#000000"
}

// High-contrast variant (DESIGN-17, D-81, Phase 7): pure content colours and
// stronger borders/lines for the accessibility setting. Called by
// buildFromRoles when opts.contrast is true.
function contrastRoles(roles, dark) {
    var out = {}
    for (var k in roles)
        out[k] = roles[k]
    out.onSurface = dark ? "#FFFFFF" : "#000000"
    out.onBackground = out.onSurface
    out.onSurfaceVariant = dark ? "#F4F4F4" : "#101010"
    out.outline = dark ? "#F0F0F0" : "#181818"
    out.outlineVariant = dark ? "#C8C8C8" : "#3A3A3A"
    out.surfaceVariant = mix(roles.surfaceVariant, out.onSurface, 0.72)
    out.surfaceContainerLowest = mix(roles.surface, out.onSurface, dark ? 0.95 : 0.99)
    out.surfaceContainerLow = mix(roles.surface, out.onSurface, dark ? 0.93 : 0.96)
    out.surfaceContainer = mix(roles.surface, out.onSurface, dark ? 0.90 : 0.93)
    out.surfaceContainerHigh = mix(roles.surface, out.onSurface, dark ? 0.87 : 0.90)
    out.surfaceContainerHighest = mix(roles.surface, out.onSurface, dark ? 0.84 : 0.87)
    return out
}

// Derived Material 3 roles for a generated wallpaper palette (D-131): matugen
// templates carry the documented colour keywords; the surface container scale,
// surface dim/bright, surface tint and inverse surface roles are derived here
// from surface/primary/onSurface so the palette files stay minimal and an
// unsupported template keyword can never break generation.
function deriveRoles(roles) {
    var r = {}
    for (var k in roles)
        r[k] = roles[k]
    var surface = r.surface
    var primary = r.primary
    var onSurface = r.onSurface
    r.surfaceContainerLowest = mix(surface, primary, 0.96)
    r.surfaceContainerLow = mix(surface, primary, 0.93)
    r.surfaceContainer = mix(surface, primary, 0.90)
    r.surfaceContainerHigh = mix(surface, primary, 0.86)
    r.surfaceContainerHighest = mix(surface, primary, 0.82)
    r.surfaceDim = mix(surface, onSurface, 0.94)
    r.surfaceBright = mix(surface, primary, 0.84)
    r.surfaceTint = primary
    r.inverseSurface = onSurface
    r.inverseOnSurface = surface
    return r
}

// Layer surface alias values from the role set (D-19, D-48, D-170 — the
// dots-hyprland layer model). Layer 0 is the base surface: the background
// tinted toward primary (dots colLayer0Base) with the background transparency.
// Layer 1 is surfaceContainerLow overlaid on layer 0 at 1 - contentTransparency
// and layer 2 is surfaceContainer overlaid on layer 1. Hover, active, border and
// content roles follow the dots formulas.
function layersFor(roles, opts) {
    var o = opts || {}
    var bgT = o.backgroundTransparency === undefined ? 0 : o.backgroundTransparency
    var contentT = o.contentTransparency === undefined ? 0 : o.contentTransparency
    var overlayA = Math.max(0, Math.min(1, 1 - contentT))
    var bgA = Math.max(minBlurredAlpha, Math.min(1, 1 - bgT))
    var layer0Base = mix(roles.background, roles.primary, 0.99)
    var layer1Base = roles.surfaceContainerLow
    var layer2Base = roles.surfaceContainer
    var border = mix(roles.outlineVariant, layer0Base, o.contrast ? 0.85 : 0.40)
    // Layers are solved overlay colours (dots solveOverlayColor): painted at
    // 1 - contentTransparency over the layer below they composite to the
    // surfaceContainerLow / surfaceContainer target colours.
    var layer1 = solveOverlayColor(layer0Base, layer1Base, overlayA)
    var layer2 = solveOverlayColor(layer1Base, layer2Base, overlayA)
    var layer1Hover = solveOverlayColor(layer1Base,
        mix(layer1Base, roles.onSurfaceVariant, 0.92), overlayA)
    var layer1Active = solveOverlayColor(layer1Base,
        mix(layer1Base, roles.onSurfaceVariant, 0.85), overlayA)
    var layer2Hover = solveOverlayColor(layer2Base,
        mix(layer2Base, roles.onSurface, 0.90), overlayA)
    var layer2Active = solveOverlayColor(layer2Base,
        mix(layer2Base, roles.onSurface, 0.80), overlayA)
    var layer3Base = roles.surfaceContainerHigh
    var layer3 = solveOverlayColor(layer2Base, layer3Base, overlayA)
    var layer3Hover = solveOverlayColor(layer3Base,
        mix(layer3Base, roles.onSurface, 0.90), overlayA)
    var layer3Active = solveOverlayColor(layer3Base,
        mix(layer3Base, roles.onSurface, 0.80), overlayA)
    // Dots layer 4 (NotificationActionButton, StyledRectangle.Control) and the
    // opaque background-surface-container used behind notification cards.
    var layer4Base = roles.surfaceContainerHighest
    var layer4 = solveOverlayColor(layer3Base, layer4Base, overlayA)
    var layer4Hover = solveOverlayColor(layer4Base,
        mix(layer4Base, roles.onSurface, 0.90), overlayA)
    var layer4Active = solveOverlayColor(layer4Base,
        mix(layer4Base, roles.onSurface, 0.80), overlayA)
    return {
        colLayer0Base: layer0Base,
        colLayer0: withAlpha(layer0Base, bgA),
        // Layer 0 for windows that Hyprland does not blur: at most the
        // automatic transparency, so text behind stays faint (D-320).
        colLayer0NoBlur: withAlpha(layer0Base, 1 - (o.noBlurTransparency || 0)),
        colOnLayer0: roles.onBackground,
        colLayer0Hover: withAlpha(mix(layer0Base, roles.onBackground, 0.90), bgA),
        colLayer0Active: withAlpha(mix(layer0Base, roles.onBackground, 0.80), bgA),
        colLayer0Border: border,

        colLayer1Base: layer1Base,
        colLayer1: layer1,
        colOnLayer1: roles.onSurfaceVariant,
        colOnLayer1Inactive: mix(roles.onSurfaceVariant, layer1Base, 0.45),
        // Secondary text that stays at 4.5:1 or better on layer 1 (D-308).
        colOnLayer1Muted: mix(roles.onSurfaceVariant, layer1Base, 0.80),
        colLayer1Hover: layer1Hover,
        colLayer1Active: layer1Active,
        colLayer1Border: border,

        colLayer2Base: layer2Base,
        colLayer2: layer2,
        colOnLayer2: roles.onSurface,
        colLayer2Hover: layer2Hover,
        colLayer2Active: layer2Active,
        colLayer2Border: border,

        colLayer3Base: layer3Base,
        colLayer3: layer3,
        colOnLayer3: roles.onSurface,
        colLayer3Hover: layer3Hover,
        colLayer3Active: layer3Active,
        colLayer3Border: border,

        colLayer4Base: layer4Base,
        colLayer4: layer4,
        colOnLayer4: roles.onSurface,
        colLayer4Hover: layer4Hover,
        colLayer4Active: layer4Active,
        colLayer4Border: border,

        colBackgroundSurfaceContainer: roles.surfaceContainer,
        colOnBackgroundSurfaceContainer: roles.onSurface,
        colBackgroundSurfaceContainerHover: mix(roles.surfaceContainer,
            roles.onSurface, 0.90),
        colBackgroundSurfaceContainerActive: mix(roles.surfaceContainer,
            roles.onSurface, 0.80)
    }
}

function buildFromRoles(roles, dark, opts) {
    var o = opts || {}
    var r = o.contrast ? contrastRoles(roles, dark) : roles
    var p = {
        // Material 3 roles
        m3background: r.background,
        m3onBackground: r.onBackground,
        m3surface: r.surface,
        m3onSurface: r.onSurface,
        m3surfaceDim: r.surfaceDim,
        m3surfaceBright: r.surfaceBright,
        m3surfaceContainerLowest: r.surfaceContainerLowest,
        m3surfaceContainerLow: r.surfaceContainerLow,
        m3surfaceContainer: r.surfaceContainer,
        m3surfaceContainerHigh: r.surfaceContainerHigh,
        m3surfaceContainerHighest: r.surfaceContainerHighest,
        m3surfaceVariant: r.surfaceVariant,
        m3onSurfaceVariant: r.onSurfaceVariant,
        m3inverseSurface: r.inverseSurface,
        m3inverseOnSurface: r.inverseOnSurface,
        m3inversePrimary: r.inversePrimary,
        m3surfaceTint: r.surfaceTint,
        m3primary: r.primary,
        m3onPrimary: r.onPrimary,
        m3primaryContainer: r.primaryContainer,
        m3onPrimaryContainer: r.onPrimaryContainer,
        m3secondary: r.secondary,
        m3onSecondary: r.onSecondary,
        m3secondaryContainer: r.secondaryContainer,
        m3onSecondaryContainer: r.onSecondaryContainer,
        m3tertiary: r.tertiary,
        m3onTertiary: r.onTertiary,
        m3tertiaryContainer: r.tertiaryContainer,
        m3onTertiaryContainer: r.onTertiaryContainer,
        m3outline: r.outline,
        m3outlineVariant: r.outlineVariant,
        m3error: r.error,
        m3onError: r.onError,
        m3errorContainer: r.errorContainer,
        m3onErrorContainer: r.onErrorContainer,
        m3success: r.success,
        m3onSuccess: r.onSuccess,
        m3successContainer: r.successContainer,
        m3onSuccessContainer: r.onSuccessContainer,
        m3shadow: r.shadow,
        m3scrim: r.scrim,

        colBackground: r.background,
        colOnBackground: r.onBackground,
        colSurface: r.surface,
        colOnSurface: r.onSurface,
        colSurfaceDim: r.surfaceDim,
        colSurfaceBright: r.surfaceBright,
        colSurfaceContainerLowest: r.surfaceContainerLowest,
        colSurfaceContainerLow: r.surfaceContainerLow,
        colSurfaceContainer: r.surfaceContainer,
        colSurfaceContainerHigh: r.surfaceContainerHigh,
        colSurfaceContainerHighest: r.surfaceContainerHighest,
        colSurfaceVariant: r.surfaceVariant,
        colOnSurfaceVariant: r.onSurfaceVariant,

        colInverseSurface: r.inverseSurface,
        colInverseOnSurface: r.inverseOnSurface,
        colInversePrimary: r.inversePrimary,
        colSurfaceTint: r.surfaceTint,

        colPrimary: r.primary,
        colOnPrimary: r.onPrimary,
        colPrimaryContainer: r.primaryContainer,
        colOnPrimaryContainer: r.onPrimaryContainer,
        colPrimaryHover: mix(r.primary, dark ? "#FFFFFF" : "#000000", 0.90),
        colPrimaryActive: mix(r.primary, dark ? "#FFFFFF" : "#000000", 0.80),
        colPrimaryContainerHover: mix(r.primaryContainer, r.onPrimaryContainer, 0.90),
        colPrimaryContainerActive: mix(r.primaryContainer, r.onPrimaryContainer, 0.80),

        colSecondary: r.secondary,
        colOnSecondary: r.onSecondary,
        colSecondaryHover: mix(r.secondary, dark ? "#FFFFFF" : "#000000", 0.90),
        colSecondaryActive: mix(r.secondary, dark ? "#FFFFFF" : "#000000", 0.80),
        colSecondaryContainer: r.secondaryContainer,
        colSecondaryContainerMuted: withAlpha(r.secondaryContainer, 0.6),
        colSecondaryContainerHover: mix(r.secondaryContainer, r.onSecondaryContainer, 0.90),
        colSecondaryContainerActive: mix(r.secondaryContainer, r.onSecondaryContainer, 0.80),
        colOnSecondaryContainer: r.onSecondaryContainer,

        colTertiary: r.tertiary,
        colOnTertiary: r.onTertiary,
        colTertiaryContainer: r.tertiaryContainer,
        colOnTertiaryContainer: r.onTertiaryContainer,

        colError: r.error,
        colOnError: r.onError,
        colErrorContainer: r.errorContainer,
        colOnErrorContainer: r.onErrorContainer,

        colSuccess: r.success,
        colOnSuccess: r.onSuccess,
        colSuccessContainer: r.successContainer,
        colOnSuccessContainer: r.onSuccessContainer,

        colOutline: r.outline,
        colOutlineVariant: r.outlineVariant,
        colShadow: r.shadow,
        colScrim: r.scrim,

        // Semantic aliases (D-5, D-19, D-170 — dots uses outline for subtext)
        colSubtext: r.outline,
        colErrorHover: mix(r.errorContainer, r.onErrorContainer, 0.90),
        colErrorActive: mix(r.errorContainer, r.onErrorContainer, 0.80),
        colErrorContainerHover: mix(r.errorContainer, r.onErrorContainer, 0.90),
        colErrorContainerActive: mix(r.errorContainer, r.onErrorContainer, 0.80),
        colTooltip: r.inverseSurface,
        colOnTooltip: r.inverseOnSurface,

        // Overlays and glows (D-48)
        colScrim50: withAlpha(r.scrim, 0.5),
        colShadow70: withAlpha(r.shadow, 0.7),
        colPrimaryGlow: withAlpha(r.primary, 0.12),
        colSecondaryGlow: withAlpha(r.secondaryContainer, 0.08),

        // Terminal colour roles (D-18/D-19, D-184): palette-tool.py writes
        // term0…term15 into the palette files; fall back to palette roles
        // when a file predates terminal generation.
        term0: r.term0 !== undefined ? r.term0 : r.background,
        term1: r.term1 !== undefined ? r.term1 : r.error,
        term2: r.term2 !== undefined ? r.term2 : r.success,
        term3: r.term3 !== undefined ? r.term3 : r.tertiary,
        term4: r.term4 !== undefined ? r.term4 : r.primary,
        term5: r.term5 !== undefined ? r.term5 : r.secondary,
        term6: r.term6 !== undefined ? r.term6 : r.tertiaryContainer,
        term7: r.term7 !== undefined ? r.term7 : r.onSurface,
        term8: r.term8 !== undefined ? r.term8 : r.outline,
        term9: r.term9 !== undefined ? r.term9 : r.errorContainer,
        term10: r.term10 !== undefined ? r.term10 : r.successContainer,
        term11: r.term11 !== undefined ? r.term11 : r.onTertiaryContainer,
        term12: r.term12 !== undefined ? r.term12 : r.onPrimaryContainer,
        term13: r.term13 !== undefined ? r.term13 : r.onSecondaryContainer,
        term14: r.term14 !== undefined ? r.term14 : r.inversePrimary,
        term15: r.term15 !== undefined ? r.term15 : r.inverseOnSurface,

        // Settings window (D-316): rows stand out from the card in both modes.
        colSettingsCard: dark ? r.surfaceContainerLow : r.surfaceContainer,
        colSettingsRow: dark ? r.surfaceContainerHigh : r.surface,
        colSettingsField: dark ? r.surfaceBright : r.surfaceContainerHigh,

        dark: !!dark,
        // Background auto-transparency (D-48); 0 until the palette generator
        // records wallpaper vibrancy in the palette file (Phase 7)
        backgroundTransparency: 0
    }
    var layers = layersFor(r, o)
    for (var key in layers)
        p[key] = layers[key]
    // In light mode the window is darker than its rows (D-316).
    // Never fully opaque: Qt fixes the opaque region and alpha channel of a
    // window when it is created, and blur then stays off when it becomes
    // translucent later (D-321).
    var windowA = Math.max(minBlurredAlpha,
        Math.min(maxWindowAlpha, 1 - (o.windowTransparency || 0)))
    p.colSettingsWindow = withAlpha(dark ? p.colLayer0Base : r.surfaceContainerHighest,
        windowA)
    p.colFilesWindow = withAlpha(p.colLayer0Base, windowA)
    // App launcher (D-355): rows stand out from the card colour. It keeps enough
    // of it for the names, headings and categories that lie on it directly.
    p.colLauncher = withAlpha(p.colSettingsCard,
        Math.max(launcherMinAlpha, 1 - (o.windowTransparency || 0)))
    return p
}

function darkPalette() {
    return buildFromRoles(darkRoles, true)
}

function lightPalette() {
    return buildFromRoles(lightRoles, false)
}

// Merge a palette file (JSON object of Material 3 role names, e.g. "primary",
// "surface", "onSurface") over a base role set. Unknown keys are ignored.
function mergeRoles(base, obj) {
    var out = {}
    for (var k in base)
        out[k] = base[k]
    if (!obj || typeof obj !== "object")
        return out
    var aliases = {
        background: "background",
        on_background: "onBackground",
        surface: "surface",
        on_surface: "onSurface",
        surface_dim: "surfaceDim",
        surface_bright: "surfaceBright",
        surface_container_lowest: "surfaceContainerLowest",
        surface_container_low: "surfaceContainerLow",
        surface_container: "surfaceContainer",
        surface_container_high: "surfaceContainerHigh",
        surface_container_highest: "surfaceContainerHighest",
        surface_variant: "surfaceVariant",
        on_surface_variant: "onSurfaceVariant",
        inverse_surface: "inverseSurface",
        inverse_on_surface: "inverseOnSurface",
        inverse_primary: "inversePrimary",
        surface_tint: "surfaceTint",
        primary: "primary",
        on_primary: "onPrimary",
        primary_container: "primaryContainer",
        on_primary_container: "onPrimaryContainer",
        secondary: "secondary",
        on_secondary: "onSecondary",
        secondary_container: "secondaryContainer",
        on_secondary_container: "onSecondaryContainer",
        tertiary: "tertiary",
        on_tertiary: "onTertiary",
        tertiary_container: "tertiaryContainer",
        on_tertiary_container: "onTertiaryContainer",
        error: "error",
        on_error: "onError",
        error_container: "errorContainer",
        on_error_container: "onErrorContainer",
        success: "success",
        on_success: "onSuccess",
        success_container: "successContainer",
        on_success_container: "onSuccessContainer",
        outline: "outline",
        outline_variant: "outlineVariant",
        shadow: "shadow",
        scrim: "scrim",
        term0: "term0",
        term1: "term1",
        term2: "term2",
        term3: "term3",
        term4: "term4",
        term5: "term5",
        term6: "term6",
        term7: "term7",
        term8: "term8",
        term9: "term9",
        term10: "term10",
        term11: "term11",
        term12: "term12",
        term13: "term13",
        term14: "term14",
        term15: "term15"
    }
    for (var key in obj) {
        var v = obj[key]
        if (typeof v !== "string" || v.charAt(0) !== "#")
            continue
        if (aliases[key])
            out[aliases[key]] = v
        else if (base[key] !== undefined)
            out[key] = v
    }
    return out
}

// --- Flat default-dark tokens (greeter compatibility, static baseline) -------
// The greeter runs as its own Quickshell process under cage; greeter.sh deploys
// a copy of this directory inside its config root and the greeter imports it
// with `import "shared/Tokens.js" as Tokens` (Quickshell blackholes imports
// that leave the config directory — D-121). It uses the dark baseline until the
// live palette service is wired there too (Phase 6/7).

var __dark = darkPalette()
var colBackground = __dark.colBackground
var colOnBackground = __dark.colOnBackground
var colSurface = __dark.colSurface
var colOnSurface = __dark.colOnSurface
var colSurfaceDim = __dark.colSurfaceDim
var colSurfaceBright = __dark.colSurfaceBright
var colSurfaceContainerLowest = __dark.colSurfaceContainerLowest
var colSurfaceContainerLow = __dark.colSurfaceContainerLow
var colSurfaceContainer = __dark.colSurfaceContainer
var colSurfaceContainerHigh = __dark.colSurfaceContainerHigh
var colSurfaceContainerHighest = __dark.colSurfaceContainerHighest
var colSurfaceVariant = __dark.colSurfaceVariant
var colOnSurfaceVariant = __dark.colOnSurfaceVariant

var colInverseSurface = __dark.colInverseSurface
var colInverseOnSurface = __dark.colInverseOnSurface
var colInversePrimary = __dark.colInversePrimary
var colSurfaceTint = __dark.colSurfaceTint

var colPrimary = __dark.colPrimary
var colOnPrimary = __dark.colOnPrimary
var colPrimaryContainer = __dark.colPrimaryContainer
var colOnPrimaryContainer = __dark.colOnPrimaryContainer
var colPrimaryHover = __dark.colPrimaryHover
var colPrimaryActive = __dark.colPrimaryActive
var colPrimaryContainerHover = __dark.colPrimaryContainerHover
var colPrimaryContainerActive = __dark.colPrimaryContainerActive

var colSecondary = __dark.colSecondary
var colOnSecondary = __dark.colOnSecondary
var colSecondaryHover = __dark.colSecondaryHover
var colSecondaryActive = __dark.colSecondaryActive
var colSecondaryContainer = __dark.colSecondaryContainer
var colSecondaryContainerHover = __dark.colSecondaryContainerHover
var colOnSecondaryContainer = __dark.colOnSecondaryContainer

var colTertiary = __dark.colTertiary
var colOnTertiary = __dark.colOnTertiary
var colTertiaryContainer = __dark.colTertiaryContainer
var colOnTertiaryContainer = __dark.colOnTertiaryContainer

var colError = __dark.colError
var colOnError = __dark.colOnError
var colErrorContainer = __dark.colErrorContainer
var colOnErrorContainer = __dark.colOnErrorContainer

var colSuccess = __dark.colSuccess
var colOnSuccess = __dark.colOnSuccess
var colSuccessContainer = __dark.colSuccessContainer
var colOnSuccessContainer = __dark.colOnSuccessContainer

var colOutline = __dark.colOutline
var colOutlineVariant = __dark.colOutlineVariant
var colShadow = __dark.colShadow
var colScrim = __dark.colScrim

var colLayer0 = __dark.colLayer0
var colOnLayer0 = __dark.colOnLayer0
var colLayer0Hover = __dark.colLayer0Hover
var colLayer0Active = __dark.colLayer0Active
var colLayer0Border = __dark.colLayer0Border

var colLayer1 = __dark.colLayer1
var colOnLayer1 = __dark.colOnLayer1
var colLayer1Hover = __dark.colLayer1Hover
var colLayer1Active = __dark.colLayer1Active
var colLayer1Border = __dark.colLayer1Border

var colLayer2 = __dark.colLayer2
var colOnLayer2 = __dark.colOnLayer2
var colLayer2Hover = __dark.colLayer2Hover
var colLayer2Active = __dark.colLayer2Active
var colLayer2Border = __dark.colLayer2Border

var colLayer3 = __dark.colLayer3
var colOnLayer3 = __dark.colOnLayer3
var colLayer3Hover = __dark.colLayer3Hover
var colLayer3Active = __dark.colLayer3Active
var colLayer3Border = __dark.colLayer3Border

var colLayer4 = __dark.colLayer4
var colOnLayer4 = __dark.colOnLayer4
var colLayer4Hover = __dark.colLayer4Hover
var colLayer4Active = __dark.colLayer4Active
var colLayer4Border = __dark.colLayer4Border

var colBackgroundSurfaceContainer = __dark.colBackgroundSurfaceContainer
var colOnBackgroundSurfaceContainer = __dark.colOnBackgroundSurfaceContainer
var colBackgroundSurfaceContainerHover = __dark.colBackgroundSurfaceContainerHover
var colBackgroundSurfaceContainerActive = __dark.colBackgroundSurfaceContainerActive

var colSubtext = __dark.colSubtext
var colPrimaryGlow = __dark.colPrimaryGlow
var colSecondaryGlow = __dark.colSecondaryGlow
var colScrim50 = __dark.colScrim50
var colShadow70 = __dark.colShadow70

// URL of a local file. Unlike encodeURI() it also encodes # and ? in names.
function fileUrl(path) {
    return path === "" ? "" : "file://" + String(path).split("/").map(encodeURIComponent).join("/")
}

.pragma library

// Design tokens — static Material 3 dark baseline for the greeter (Phase 5,
// LOGIN-2, DESIGN-2/3/7/8/9/10/11/15, D-18, D-19, D-23, D-24, D-46, D-47, D-48,
// D-95). The primary is the same static default as the Hyprland border (#8FCFD9)
// until the wallpaper-derived palette service of Phase 6 generates the live
// dark/light palette (DESIGN-4). Phase 6 replaces this local copy with the
// shared token module in the shell configuration.

// --- Colour: Material 3 roles (dark baseline, D-19) -------------------------
var colBackground = "#101416"
var colOnBackground = "#E0E3E5"
var colSurface = "#101416"
var colOnSurface = "#E0E3E5"
var colSurfaceDim = "#101416"
var colSurfaceBright = "#363A3C"
var colSurfaceContainerLowest = "#0B0F11"
var colSurfaceContainerLow = "#181C1E"
var colSurfaceContainer = "#1C2022"
var colSurfaceContainerHigh = "#262A2C"
var colSurfaceContainerHighest = "#313537"
var colSurfaceVariant = "#3F484A"
var colOnSurfaceVariant = "#BFC8CA"

var colInverseSurface = "#E0E3E5"
var colInverseOnSurface = "#2D3133"
var colInversePrimary = "#4A6267"
var colSurfaceTint = "#8FCFD9"

var colPrimary = "#8FCFD9"
var colOnPrimary = "#00363D"
var colPrimaryContainer = "#234D54"
var colOnPrimaryContainer = "#ABEBF5"
var colPrimaryHover = "#A9DDE6"
var colPrimaryActive = "#C2ECF3"

var colSecondary = "#B1CBD0"
var colOnSecondary = "#1C3438"
var colSecondaryContainer = "#334B4F"
var colOnSecondaryContainer = "#CCE7EC"

var colTertiary = "#B6C4EB"
var colOnTertiary = "#212E4D"
var colTertiaryContainer = "#384563"
var colOnTertiaryContainer = "#D9E2FF"

var colError = "#FFB4AB"
var colOnError = "#690005"
var colErrorContainer = "#93000A"
var colOnErrorContainer = "#FFDAD6"

var colSuccess = "#8FD99F"
var colOnSuccess = "#00390F"
var colSuccessContainer = "#0F5226"
var colOnSuccessContainer = "#ABF2B8"

var colOutline = "#8A9294"
var colOutlineVariant = "#3F484A"
var colShadow = "#000000"
var colScrim = "#000000"

// --- Colour: layered surface aliases (D-19, D-48 state mixes, content 0.90) --
// Card (layer 0) is near-opaque content over the background; layer 1 nests
// inside it; layer 2 is the confirm dialog level.
var colLayer0 = "#E61C2022"
var colOnLayer0 = "#E0E3E5"
var colLayer0Hover = "#F2262A2C"
var colLayer0Active = "#FF313537"
var colLayer0Border = "#663F484A"

var colLayer1 = "#F2262A2C"
var colOnLayer1 = "#E0E3E5"
var colLayer1Hover = "#FF313537"
var colLayer1Active = "#FF3C4042"
var colLayer1Border = "#663F484A"

var colLayer2 = "#FF313537"
var colOnLayer2 = "#E0E3E5"
var colLayer2Hover = "#FF3C4042"
var colLayer2Active = "#FF484C4E"
var colLayer2Border = "#663F484A"

// Semantic shortcuts
var colSubtext = colOnSurfaceVariant

// Decorative background glows (primary / secondary at low alpha)
var colPrimaryGlow = "#1F8FCFD9"
var colSecondaryGlow = "#14334B4F"

// Scrim at 50 % and shadow at 70 % (D-48)
var colScrim50 = "#80000000"
var colShadow70 = "#B3000000"

// --- Shape & rounding (D-23) -------------------------------------------------
var radiusVerySmall = 8
var radiusSmall = 12
var radiusNormal = 17
var radiusLarge = 23
var radiusVeryLarge = 30
var radiusFull = 9999

// --- Spacing & sizes (D-46, DESIGN-15) --------------------------------------
var gapTiny = 2
var gapSmall = 5
var gapMedium = 10
var gapLarge = 16
var gapHuge = 24

var cardPadding = 28
var cardWidth = 440
var touchTarget = 44
var iconSize = 20
var iconSizeLarge = 24

// --- Typography (D-24, D-46) -------------------------------------------------
var fontMain = "Rubik"
var fontTitle = "Space Grotesk"
var fontMono = "JetBrainsMono NF"
var fontIcon = "Material Symbols Rounded"

var fontSizeSmallest = 10
var fontSizeSmaller = 12
var fontSizeSmallie = 13
var fontSizeSmall = 15
var fontSizeNormal = 16
var fontSizeLarge = 17
var fontSizeLarger = 19
var fontSizeHuge = 22

var weightBody = 450
var weightTitle = 550

// --- Motion (D-25, D-47) -----------------------------------------------------
var durationExit = 200
var durationEffects = 200
var durationMenu = 350
var durationFastSpatial = 350
var durationEnter = 400
var durationDefaultSpatial = 500
var durationSlowSpatial = 650

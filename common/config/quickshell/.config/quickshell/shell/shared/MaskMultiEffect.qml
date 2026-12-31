import QtQuick
import QtQuick.Effects

// Masking helper — dots-hyprland MaskMultiEffect (D-219). Sizes are set by
// the caller; maskTexture/maskSourceObject come from MultiEffect.
MultiEffect {
    maskEnabled: true
    maskThresholdMin: 0.5
    maskSpreadAtMin: 1
}

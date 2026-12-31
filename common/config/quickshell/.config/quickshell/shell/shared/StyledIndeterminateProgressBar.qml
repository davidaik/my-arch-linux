import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Indeterminate progress indicator — dots-hyprland
// StyledIndeterminateProgressBar (D-219). Uses the primary colour via a
// Material-free basic indeterminate control (the animated fill is drawn by
// the Basic style when the app runs with the Basic style like Quickshell).
ProgressBar {
    indeterminate: true
}

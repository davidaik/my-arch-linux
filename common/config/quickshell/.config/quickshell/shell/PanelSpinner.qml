import "shared"
import "shared/Tokens.js" as Tokens

// Loading indicator of the Wi-Fi and Bluetooth panels (D-340); it stands still
// with Reduce motion.
MaterialLoadingIndicator {
    implicitSize: Tokens.panelSpinnerSize
    loading: visible && !Theme.reduceMotion
}

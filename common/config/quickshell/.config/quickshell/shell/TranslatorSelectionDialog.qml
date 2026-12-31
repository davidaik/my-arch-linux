import QtQuick
import "shared"

// dots-hyprland SelectionDialog (D-214, D-219): thin wrapper over the shared
// SelectionDialog widget (scrim, surfaceContainerHigh card, StyledRadioButton
// list and Cancel/OK DialogButtons). The translator sidebar binds the same
// properties/signals the dots dialog exposes.
SelectionDialog {
    id: dialogRoot
}

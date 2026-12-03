import QtQuick 2.0
import Sailfish.Silica 1.0

// Confirmation before anything changes the pass on the server.
Dialog {
    id: dialog
    property string titel
    property string nachricht
    Column {
        width: parent.width
        spacing: Theme.paddingLarge
        DialogHeader { acceptText: "Ja"; cancelText: "Abbrechen" }
        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            text: titel
            font.pixelSize: Theme.fontSizeLarge
            color: Theme.highlightColor
            wrapMode: Text.Wrap
        }
        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            text: dialog.nachricht
            wrapMode: Text.Wrap
        }
    }
}

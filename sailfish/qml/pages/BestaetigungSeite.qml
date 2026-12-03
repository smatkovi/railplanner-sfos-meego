import QtQuick 2.0
import Sailfish.Silica 1.0
import "../rp.js" as R

// Confirmation before anything changes the pass on the server.
Dialog {
    id: dialog
    property string titel
    property string nachricht
    // optional switch, e.g. "this travel day includes an outbound/inbound journey"
    property string schalter: ""
    property alias schalterAn: sw.checked
    Column {
        width: parent.width
        spacing: Theme.paddingLarge
        DialogHeader { acceptText: R.t("Ja", fenster.sprache); cancelText: R.t("Abbrechen", fenster.sprache) }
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
        TextSwitch {
            id: sw
            visible: dialog.schalter !== ""
            text: dialog.schalter
        }
    }
}

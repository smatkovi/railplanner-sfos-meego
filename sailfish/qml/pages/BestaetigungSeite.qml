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
    // optional text field, e.g. the passport number the server wants first
    property string feld: ""
    property string feldHinweis: ""
    readonly property string feldText: eingabe.text.replace(/\s/g, "").toUpperCase()
    canAccept: feld === "" || feldText !== ""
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
        TextField {
            id: eingabe
            visible: dialog.feld !== ""
            width: parent.width
            label: dialog.feld
            placeholderText: dialog.feld
            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            EnterKey.enabled: dialog.canAccept
            EnterKey.onClicked: dialog.accept()
        }
        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            visible: dialog.feld !== "" && dialog.feldHinweis !== ""
            text: dialog.feldHinweis
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.secondaryHighlightColor
            wrapMode: Text.Wrap
        }
        TextSwitch {
            id: sw
            visible: dialog.schalter !== ""
            text: dialog.schalter
        }
    }
}

import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// Confirmation before anything changes the pass on the server.
//   frage.stellen("Titel", "Text", function () { ... })
QueryDialog {
    id: d
    property variant aktion: null
    property variant nein: null
    acceptButtonText: R.t("Ja", fenster.sprache)
    rejectButtonText: R.t("Abbrechen", fenster.sprache)
    function stellen(titel, text, f) {
        d.acceptButtonText = R.t("Ja", fenster.sprache)
        d.rejectButtonText = R.t("Abbrechen", fenster.sprache)
        d.titleText = titel
        d.message = text
        d.aktion = f
        d.nein = null
        d.open()
    }
    // yes/no question: both answers continue (no = f(false))
    function jaNein(titel, text, f) {
        d.acceptButtonText = R.t("Ja", fenster.sprache)
        d.rejectButtonText = R.t("Nein", fenster.sprache)
        d.titleText = titel
        d.message = text
        d.aktion = function () { f(true) }
        d.nein = function () { f(false) }
        d.open()
    }
    onAccepted: if (d.aktion) d.aktion()
    onRejected: if (d.nein) d.nein()
}

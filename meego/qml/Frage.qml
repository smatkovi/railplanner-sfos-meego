import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R
import "Rueckruf.js" as Rk

// Confirmation before anything changes the pass on the server.
//   frage.stellen("Titel", "Text", function () { ... })
QueryDialog {
    id: d
    acceptButtonText: R.t("Ja", fenster.sprache)
    rejectButtonText: R.t("Abbrechen", fenster.sprache)
    function stellen(titel, text, f) {
        d.acceptButtonText = R.t("Ja", fenster.sprache)
        d.rejectButtonText = R.t("Abbrechen", fenster.sprache)
        d.titleText = titel
        d.message = text
        Rk.ja = f
        Rk.nein = null
        d.open()
    }
    // yes/no question: both answers continue (no = f(false))
    function jaNein(titel, text, f) {
        d.acceptButtonText = R.t("Ja", fenster.sprache)
        d.rejectButtonText = R.t("Nein", fenster.sprache)
        d.titleText = titel
        d.message = text
        Rk.ja = function () { f(true) }
        Rk.nein = function () { f(false) }
        d.open()
    }
    onAccepted: { var f = Rk.ja; Rk.ja = null; Rk.nein = null; if (f) f() }
    onRejected: { var f = Rk.nein; Rk.ja = null; Rk.nein = null; if (f) f() }
}

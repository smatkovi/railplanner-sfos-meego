import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// Confirmation before anything changes the pass on the server.
//   frage.stellen("Titel", "Text", function () { ... })
QueryDialog {
    id: d
    property variant aktion: null
    acceptButtonText: R.t("Ja", fenster.sprache)
    rejectButtonText: R.t("Abbrechen", fenster.sprache)
    function stellen(titel, text, f) {
        d.titleText = titel
        d.message = text
        d.aktion = f
        d.open()
    }
    onAccepted: if (d.aktion) d.aktion()
}

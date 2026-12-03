import QtQuick 1.1
import com.nokia.meego 1.1

// Confirmation before anything changes the pass on the server.
//   frage.stellen("Titel", "Text", function () { ... })
QueryDialog {
    id: d
    property variant aktion: null
    acceptButtonText: "Ja"
    rejectButtonText: "Abbrechen"
    function stellen(titel, text, f) {
        d.titleText = titel
        d.message = text
        d.aktion = f
        d.open()
    }
    onAccepted: if (d.aktion) d.aktion()
}

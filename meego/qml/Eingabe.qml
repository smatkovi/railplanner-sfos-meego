import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// One line of text before a server change, e.g. the passport number.
//   Eingabe { id: eingabe; onEingegeben: ... text ... }
//   eingabe.fragen("Titel", "Hinweis")
// A signal, not a stored callback: QML 1 on Harmattan drops the arguments
// of a function called from a variant property (tested on the N9).
Sheet {
    id: d
    signal eingegeben(string text)
    property string titel: ""
    property string hinweis: ""
    acceptButtonText: R.t("Weiter", fenster.sprache)
    rejectButtonText: R.t("Abbrechen", fenster.sprache)
    function fragen(t, h) {
        d.acceptButtonText = R.t("Weiter", fenster.sprache)
        d.rejectButtonText = R.t("Abbrechen", fenster.sprache)
        d.titel = t
        d.hinweis = h
        feld.text = ""
        d.open()
        feld.forceActiveFocus()
    }
    content: Flickable {
        anchors.fill: parent
        contentHeight: spalte.height + 32
        clip: true
        Column {
            id: spalte
            x: 16
            y: 16
            width: parent.width - 32
            spacing: 16
            Label { width: parent.width; text: d.titel; font.pixelSize: 32; wrapMode: Text.WordWrap }
            Label { width: parent.width; text: d.hinweis; wrapMode: Text.WordWrap; color: "#8c8c8c" }
            TextField {
                id: feld
                width: parent.width
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                Keys.onReturnPressed: if (feld.text.replace(/\s/g, "") !== "") d.accept()
            }
        }
    }
    onAccepted: {
        var t = feld.text.replace(/\s/g, "").toUpperCase()
        feld.platformCloseSoftwareInputPanel()
        if (t !== "") d.eingegeben(t)
    }
    onRejected: feld.platformCloseSoftwareInputPanel()
}

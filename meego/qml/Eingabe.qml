import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// One line of text before a server change, e.g. the passport number.
//   eingabe.fragen("Titel", "Hinweis", function (text) { ... })
Sheet {
    id: d
    property variant aktion: null
    property string titel: ""
    property string hinweis: ""
    acceptButtonText: R.t("Weiter", fenster.sprache)
    rejectButtonText: R.t("Abbrechen", fenster.sprache)
    function fragen(t, h, f) {
        d.acceptButtonText = R.t("Weiter", fenster.sprache)
        d.rejectButtonText = R.t("Abbrechen", fenster.sprache)
        d.titel = t
        d.hinweis = h
        d.aktion = f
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
        if (t !== "" && d.aktion) d.aktion(t)
    }
    onRejected: feld.platformCloseSoftwareInputPanel()
}

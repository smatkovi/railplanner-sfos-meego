import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// Add a mobile pass: pass number + last name, then the e-mailed code.
// Afterwards the pass is bound to this phone.
Page {
    id: seite
    tools: Zurueck { }
    property Item liste
    property bool brauchtCode: false
    property string email: ""
    property string fehler: ""
    function senden() {
        seite.fehler = ""
        var w = { passNumber: nummer.text, lastName: name.text }
        if (seite.brauchtCode) w.code = code.text
        holen.senden("redeem", w)
    }
    Anfrage {
        id: holen
        ziel: Pass
        onFertig: {
            if (daten.needCode) { seite.brauchtCode = true; seite.email = daten.email || ""; code.forceActiveFocus(); return }
            if (seite.liste) {
                var l = []
                for (var i = 0; i < seite.liste.passes.length; ++i) l.push(seite.liste.passes[i])
                for (var j = 0; j < daten.passes.length; ++j) l.push(daten.passes[j])
                seite.liste.passes = l
            }
            fenster.meldung(R.t("Pass hinzugefügt.", fenster.sprache))
            pageStack.pop()
        }
        onFehler: seite.fehler = text
    }
    Kopf { id: kopf; titel: R.t("Pass hinzufügen", fenster.sprache); laedt: holen.laeuft }
    Flickable {
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: spalte.height + 300
        clip: true
        Column {
            id: spalte
            x: 16
            width: parent.width - 32
            spacing: 14
            Item { width: 1; height: 4 }
            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: 20
                color: "#fdb924"
                text: R.t("Passnummer und Nachname stehen in der Bestätigungsmail deines Kaufs. Danach ist der Pass an ", fenster.sprache)
                      + R.t("dieses Telefon gebunden; anderswo (auch in der offiziellen App) erst nach einem Umzug wieder.", fenster.sprache)
            }
            TextField { id: nummer; width: parent.width; placeholderText: R.t("Passnummer", fenster.sprache); readOnly: seite.brauchtCode
                        inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferUppercase }
            TextField { id: name; width: parent.width; placeholderText: R.t("Nachname (wie im Pass)", fenster.sprache); readOnly: seite.brauchtCode
                        inputMethodHints: Qt.ImhNoPredictiveText }
            Label {
                width: parent.width
                visible: seite.brauchtCode
                wrapMode: Text.WordWrap
                text: R.t("Eurail hat einen Code an ", fenster.sprache) + (seite.email || R.t("deine E-Mail-Adresse", fenster.sprache)) + R.t(" geschickt.", fenster.sprache)
            }
            TextField { id: code; width: parent.width; visible: seite.brauchtCode; placeholderText: R.t("Code aus der E-Mail", fenster.sprache)
                        inputMethodHints: Qt.ImhDigitsOnly | Qt.ImhNoPredictiveText }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: seite.brauchtCode ? R.t("Bestätigen", fenster.sprache) : R.t("Weiter", fenster.sprache)
                enabled: !holen.laeuft && nummer.text.length > 3 && name.text.length > 0 && (!seite.brauchtCode || code.text.length > 0)
                onClicked: seite.senden()
            }
            Label { width: parent.width; visible: seite.fehler !== ""; text: seite.fehler; wrapMode: Text.WordWrap; color: "#ff6060" }
        }
    }
}

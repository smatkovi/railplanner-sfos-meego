import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"
import "../rp.js" as R

// Add a mobile pass to this phone: pass number + last name, then the code
// Eurail sends by e-mail. Afterwards the pass is bound to this phone.
Page {
    id: seite
    signal hinzugefuegt(var passes)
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
            if (daten.needCode) {
                seite.brauchtCode = true
                seite.email = daten.email || ""
                code.forceActiveFocus()
                return
            }
            seite.hinzugefuegt(daten.passes)
            fenster.meldung("Pass hinzugefügt.")
            pageStack.pop()
        }
        onFehler: seite.fehler = text
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: spalte.height + Theme.paddingLarge
        Column {
            id: spalte
            width: parent.width
            spacing: Theme.paddingMedium
            PageHeader { title: "Pass hinzufügen" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
                text: "Passnummer und Nachname stehen in der Bestätigungsmail deines Kaufs. "
                      + "Danach ist der Pass an dieses Telefon gebunden; in einer anderen App "
                      + "(auch der offiziellen) ist er dann erst nach einem Umzug wieder sichtbar."
            }
            TextField {
                id: nummer
                width: parent.width
                label: "Passnummer"
                placeholderText: label
                readOnly: seite.brauchtCode
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferUppercase
                EnterKey.onClicked: name.forceActiveFocus()
            }
            TextField {
                id: name
                width: parent.width
                label: "Nachname (wie im Pass)"
                placeholderText: label
                readOnly: seite.brauchtCode
                inputMethodHints: Qt.ImhNoPredictiveText
                EnterKey.onClicked: if (!seite.brauchtCode) seite.senden()
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: seite.brauchtCode
                wrapMode: Text.Wrap
                text: "Eurail hat einen Code an " + (seite.email || "deine E-Mail-Adresse") + " geschickt."
            }
            TextField {
                id: code
                visible: seite.brauchtCode
                width: parent.width
                label: "Code aus der E-Mail"
                placeholderText: label
                inputMethodHints: Qt.ImhDigitsOnly | Qt.ImhNoPredictiveText
                EnterKey.onClicked: seite.senden()
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: seite.brauchtCode ? "Bestätigen" : "Weiter"
                enabled: !holen.laeuft && nummer.text.length > 3 && name.text.length > 0 && (!seite.brauchtCode || code.text.length > 0)
                onClicked: seite.senden()
            }
            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: holen.laeuft
                visible: running
                size: BusyIndicatorSize.Medium
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: seite.fehler !== ""
                text: seite.fehler
                wrapMode: Text.Wrap
                color: Theme.errorColor
            }
        }
    }
}

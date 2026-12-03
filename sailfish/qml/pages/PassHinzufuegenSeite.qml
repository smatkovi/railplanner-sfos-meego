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
            fenster.meldung(R.t("Pass hinzugefügt.", fenster.sprache))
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
            PageHeader { title: R.t("Pass hinzufügen", fenster.sprache) }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
                text: R.t("Passnummer und Nachname stehen in der Bestätigungsmail deines Kaufs. ", fenster.sprache)
                      + R.t("Danach ist der Pass an dieses Telefon gebunden; in einer anderen App ", fenster.sprache)
                      + R.t("(auch der offiziellen) ist er dann erst nach einem Umzug wieder sichtbar.", fenster.sprache)
            }
            TextField {
                id: nummer
                width: parent.width
                label: R.t("Passnummer", fenster.sprache)
                placeholderText: label
                readOnly: seite.brauchtCode
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferUppercase
                EnterKey.onClicked: name.forceActiveFocus()
            }
            TextField {
                id: name
                width: parent.width
                label: R.t("Nachname (wie im Pass)", fenster.sprache)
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
                text: R.t("Eurail hat einen Code an ", fenster.sprache) + (seite.email || R.t("deine E-Mail-Adresse", fenster.sprache)) + R.t(" geschickt.", fenster.sprache)
            }
            TextField {
                id: code
                visible: seite.brauchtCode
                width: parent.width
                label: R.t("Code aus der E-Mail", fenster.sprache)
                placeholderText: label
                inputMethodHints: Qt.ImhDigitsOnly | Qt.ImhNoPredictiveText
                EnterKey.onClicked: seite.senden()
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: seite.brauchtCode ? R.t("Bestätigen", fenster.sprache) : R.t("Weiter", fenster.sprache)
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

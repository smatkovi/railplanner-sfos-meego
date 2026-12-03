import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"
import "../rp.js" as R

// My pass: passes on this phone, their travel days and home country trips.
// Everything that changes the pass on the server asks first.
Page {
    id: seite
    property var passes: []
    property string fehler: ""

    Component.onCompleted: st.senden("status", {})
    function neuLaden() { neu.senden("refresh", {}) }
    Anfrage {
        id: st
        ziel: Pass
        onFertig: {
            seite.passes = daten.passes
            if (daten.passes.length > 0) seite.neuLaden()
        }
    }
    Anfrage {
        id: neu
        ziel: Pass
        onFertig: { seite.passes = daten.passes; seite.fehler = "" }
        onFehler: seite.fehler = "Offline – gespeicherter Stand (" + text + ")"
    }
    Anfrage {
        id: aendern
        ziel: Pass
        onFertig: {
            var l = seite.passes.slice(0)
            for (var i = 0; i < l.length; ++i) if (l[i].id === daten.id) l[i] = daten
            seite.passes = l
            fenster.meldung("Erledigt.")
        }
        onFehler: fenster.meldung(text)
    }

    function bestaetigen(titel, text, befehl, werte) {
        var d = pageStack.push(Qt.resolvedUrl("BestaetigungSeite.qml"), { titel: titel, nachricht: text })
        d.accepted.connect(function () { aendern.senden(befehl, werte) })
    }
    function datumWaehlen(fertig) {
        var d = pageStack.push("Sailfish.Silica.DatePickerDialog", { date: new Date() })
        d.accepted.connect(function () { fertig(d.year + "-" + R.zwei(d.month) + "-" + R.zwei(d.day)) })
    }
    function anzahl(a) {
        if (a === undefined || a === null) return ""
        if (typeof a === "object") return a.amount !== undefined ? a.amount : JSON.stringify(a)
        return a
    }

    SilicaListView {
        id: liste
        anchors.fill: parent
        model: seite.passes
        header: Column {
            width: liste.width
            PageHeader { title: "Mein Pass"; description: neu.laeuft || aendern.laeuft ? "verbinde …" : "" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: seite.fehler !== ""
                text: seite.fehler
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
            }
        }
        PullDownMenu {
            busy: neu.laeuft || aendern.laeuft
            MenuItem {
                text: "Pass hinzufügen"
                onClicked: {
                    var p = pageStack.push(Qt.resolvedUrl("PassHinzufuegenSeite.qml"))
                    p.hinzugefuegt.connect(function (l) { seite.passes = seite.passes.concat(l) })
                }
            }
            MenuItem { text: "Aktualisieren"; visible: seite.passes.length > 0; onClicked: seite.neuLaden() }
            MenuItem {
                text: "Meine Fahrten"
                visible: seite.passes.length > 0
                onClicked: pageStack.push(Qt.resolvedUrl("FahrtenSeite.qml"), { pass: seite.passes[0] })
            }
        }
        delegate: Column {
            id: karte
            width: liste.width
            property var p: modelData
            property bool aktiviert: !!p.start
            SectionHeader { text: p.name || "Interrail Pass" }
            DetailItem { label: "Passnummer"; value: p.passNumber || "" }
            DetailItem {
                label: "Reisende"
                value: (p.travellers || []).map(function (t) { return t.first + " " + t.last }).join(", ")
            }
            DetailItem { label: "Status"; value: String(p.state || "") }
            DetailItem {
                label: "Gültig"
                value: karte.aktiviert ? R.isoNachDatum(p.start) + " – " + R.isoNachDatum(p.end)
                                       : "noch nicht aktiviert" + (p.expiry ? " (spätestens bis " + R.isoNachDatum(p.expiry) + ")" : "")
            }
            DetailItem {
                visible: seite.anzahl(p.amount) !== ""
                label: "Reisetage"
                value: (p.travels || []).length + " von " + seite.anzahl(p.amount) + " genutzt"
            }
            Button {
                visible: !karte.aktiviert
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Pass aktivieren …"
                onClicked: seite.datumWaehlen(function (tag) {
                    seite.bestaetigen("Pass aktivieren",
                        "Erster Gültigkeitstag: " + R.isoNachDatum(tag) + ".\n\nAb diesem Tag läuft die Gültigkeit des Passes.",
                        "activate_pass", { passId: p.id, date: tag })
                })
            }
            Button {
                visible: karte.aktiviert
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Reisetag aktivieren …"
                onClicked: seite.datumWaehlen(function (tag) {
                    seite.bestaetigen("Reisetag aktivieren",
                        "Reisetag " + R.isoNachDatum(tag) + " aktivieren?\n\nDer Tag zählt dann als einer deiner Reisetage.",
                        "activate_day", { passId: p.id, date: tag, inout: false })
                })
            }
            Repeater {
                model: karte.p.travels || []
                BackgroundItem {
                    width: karte.width
                    height: Theme.itemSizeSmall
                    onClicked: pageStack.push(Qt.resolvedUrl("TicketSeite.qml"), { pass: karte.p, reise: modelData })
                    Label {
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        text: R.isoNachDatum(modelData.date) + (modelData.ticket ? "  · Ticket zeigen" : "")
                        color: highlighted ? Theme.highlightColor : Theme.primaryColor
                    }
                }
            }
            SectionHeader { text: "Heimatland-Fahrten"; visible: karte.aktiviert }
            Repeater {
                model: karte.p.inout || []
                Label {
                    x: Theme.horizontalPageMargin
                    text: modelData.date ? R.isoNachDatum(modelData.date) : "frei"
                    color: Theme.secondaryHighlightColor
                }
            }
            Button {
                visible: karte.aktiviert
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Heimatland-Fahrt eintragen …"
                onClicked: seite.datumWaehlen(function (tag) {
                    seite.bestaetigen("Heimatland-Fahrt",
                        "Fahrt aus dem oder ins Heimatland am " + R.isoNachDatum(tag) + " eintragen?\n\n"
                        + "Der Pass enthält zwei solche Fahrten (hinaus und zurück); bei einem Flexi-Pass braucht jede einen Reisetag.",
                        "activate_inout", { passId: p.id, date: tag })
                })
            }
            Item { width: 1; height: Theme.paddingLarge }
        }
        ViewPlaceholder {
            enabled: seite.passes.length === 0 && !st.laeuft
            text: "Noch kein Pass auf diesem Telefon"
            hintText: "Oben ziehen: „Pass hinzufügen“"
        }
        VerticalScrollDecorator { }
    }
}

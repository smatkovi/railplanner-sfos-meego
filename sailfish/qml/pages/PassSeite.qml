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
            // 2G: only fetch by itself when the saved state is older than 6 h
            if (daten.passes.length > 0 && daten.age > 6 * 3600) seite.neuLaden()
        }
    }
    Anfrage {
        id: neu
        ziel: Pass
        onFertig: { seite.passes = daten.passes; seite.fehler = "" }
        onFehler: seite.fehler = R.t("Offline – gespeicherter Stand (", fenster.sprache) + text + ")"
    }
    Anfrage {
        id: aendern
        ziel: Pass
        onFertig: {
            var l = seite.passes.slice(0)
            for (var i = 0; i < l.length; ++i) if (l[i].id === daten.id) l[i] = daten
            seite.passes = l
            fenster.meldung(R.t("Erledigt.", fenster.sprache))
        }
        onFehler: fenster.meldung(text)
    }

    // nummer: the server wants the passport/ID number before activation
    function bestaetigen(titel, text, befehl, werte, nummer) {
        var d = pageStack.push(Qt.resolvedUrl("BestaetigungSeite.qml"), {
            titel: titel, nachricht: text,
            feld: nummer ? R.t("Reisepass- oder Ausweisnummer", fenster.sprache) : "",
            feldHinweis: R.t("Wie in der offiziellen App: Vor der Aktivierung kommt die Nummer des Dokuments, mit dem du reist, auf den Pass. Der Schaffner kann sie mit dem Ausweis vergleichen.", fenster.sprache)
        })
        d.accepted.connect(function () {
            if (nummer) werte.passport = d.feldText
            aendern.senden(befehl, werte)
        })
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
            PageHeader { title: R.t("Mein Pass", fenster.sprache); description: neu.laeuft || aendern.laeuft ? R.t("verbinde …", fenster.sprache) : "" }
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
                text: R.t("Pass hinzufügen", fenster.sprache)
                onClicked: {
                    var p = pageStack.push(Qt.resolvedUrl("PassHinzufuegenSeite.qml"))
                    p.hinzugefuegt.connect(function (l) { seite.passes = seite.passes.concat(l) })
                }
            }
            MenuItem { text: R.t("Aktualisieren", fenster.sprache); visible: seite.passes.length > 0; onClicked: seite.neuLaden() }
            MenuItem {
                text: R.t("Meine Fahrten", fenster.sprache)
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
            DetailItem { label: R.t("Passnummer", fenster.sprache); value: p.passNumber || "" }
            DetailItem {
                label: R.t("Reisende", fenster.sprache)
                value: (p.travellers || []).map(function (t) { return t.first + " " + t.last }).join(", ")
            }
            DetailItem { label: R.t("Status", fenster.sprache); value: String(p.state || "") }
            DetailItem {
                label: R.t("Gültig", fenster.sprache)
                value: karte.aktiviert ? R.isoNachDatum(p.start, fenster.sprache) + " – " + R.isoNachDatum(p.end, fenster.sprache)
                                       : R.t("noch nicht aktiviert", fenster.sprache) + (p.expiry ? R.t(" (spätestens bis ", fenster.sprache) + R.isoNachDatum(p.expiry, fenster.sprache) + ")" : "")
            }
            DetailItem {
                visible: seite.anzahl(p.amount) !== ""
                label: R.t("Reisetage", fenster.sprache)
                value: (p.travels || []).length + R.t(" von ", fenster.sprache) + seite.anzahl(p.amount) + R.t(" genutzt", fenster.sprache)
            }
            Button {
                visible: !karte.aktiviert
                anchors.horizontalCenter: parent.horizontalCenter
                text: R.t("Pass aktivieren …", fenster.sprache)
                onClicked: seite.datumWaehlen(function (tag) {
                    seite.bestaetigen(R.t("Pass aktivieren", fenster.sprache),
                        R.t("Erster Gültigkeitstag: ", fenster.sprache) + R.isoNachDatum(tag, fenster.sprache) + R.t(".\n\nAb diesem Tag läuft die Gültigkeit des Passes.", fenster.sprache),
                        "activate_pass", { passId: p.id, date: tag }, p.needPassport)
                })
            }
            Button {
                visible: karte.aktiviert
                anchors.horizontalCenter: parent.horizontalCenter
                text: R.t("Reisetag aktivieren …", fenster.sprache)
                onClicked: seite.datumWaehlen(function (tag) {
                    var d = pageStack.push(Qt.resolvedUrl("BestaetigungSeite.qml"), {
                        titel: R.t("Reisetag aktivieren", fenster.sprache),
                        nachricht: R.t("Reisetag ", fenster.sprache) + R.isoNachDatum(tag, fenster.sprache) + R.t(" aktivieren", fenster.sprache)
                                   + R.t("?\n\nDer Tag zählt dann als einer deiner Reisetage.", fenster.sprache),
                        schalter: R.t("Dieser Reisetag enthält eine Fahrt aus dem oder ins Heimatland", fenster.sprache)
                    })
                    d.accepted.connect(function () {
                        aendern.senden("activate_day", { passId: p.id, date: tag, inout: d.schalterAn })
                    })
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
                        text: R.isoNachDatum(modelData.date, fenster.sprache) + (modelData.ticket ? R.t("  · Ticket zeigen", fenster.sprache) : "")
                        color: highlighted ? Theme.highlightColor : Theme.primaryColor
                    }
                }
            }
            SectionHeader { text: R.t("Heimatland-Fahrten (Ausreise/Einreise)", fenster.sprache); visible: karte.aktiviert }
            DetailItem {
                visible: karte.aktiviert && !!karte.p.inout && karte.p.inout.length > 0
                label: R.t("Heimatland-Fahrten", fenster.sprache)
                value: R.ausreisenText(karte.p, fenster.sprache)
            }
            Repeater {
                model: karte.p.inout || []
                Label {
                    x: Theme.horizontalPageMargin
                    text: modelData.date ? R.isoNachDatum(modelData.date, fenster.sprache) : R.t("frei", fenster.sprache)
                    color: Theme.secondaryHighlightColor
                }
            }
            Button {
                visible: karte.aktiviert
                anchors.horizontalCenter: parent.horizontalCenter
                text: R.t("Heimatland-Fahrt eintragen …", fenster.sprache)
                onClicked: seite.datumWaehlen(function (tag) {
                    seite.bestaetigen(R.t("Heimatland-Fahrt", fenster.sprache),
                        R.t("Fahrt aus dem oder ins Heimatland am ", fenster.sprache) + R.isoNachDatum(tag, fenster.sprache)
                        + R.t(" verwenden?\n\nWie viele solcher Fahrten dein Pass enthält, legt Eurail fest (siehe Mein Pass).", fenster.sprache),
                        "activate_inout", { passId: p.id, date: tag })
                })
            }
            Item { width: 1; height: Theme.paddingLarge }
        }
        ViewPlaceholder {
            enabled: seite.passes.length === 0 && !st.laeuft
            text: R.t("Noch kein Pass auf diesem Telefon", fenster.sprache)
            hintText: R.t("Oben ziehen: „Pass hinzufügen“", fenster.sprache)
        }
        VerticalScrollDecorator { }
    }
}

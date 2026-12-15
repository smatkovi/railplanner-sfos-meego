import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"
import "../rp.js" as R

// My Trip: journeys added to the pass. Check in to each train when you board;
// the checked-in trains of a day show on that day's ticket. A flexi pass
// needs the travel day activated -- offered (with confirmation) on check-in.
Page {
    id: seite
    property var pass
    property var fahrten: []

    Component.onCompleted: laden.senden("trips", {})
    Anfrage { id: laden; ziel: Pass; onFertig: seite.fahrten = daten.trips }
    Anfrage {
        id: aendern
        ziel: Pass
        onFertig: { if (daten.trips) seite.fahrten = daten.trips; if (daten.id) seite.pass = daten }
        onFehler: fenster.meldung(text)
    }
    // activate the day first, then check in
    property var warteCheckin: null
    Anfrage {
        id: tagAn
        ziel: Pass
        onFertig: {
            seite.pass = daten
            if (seite.warteCheckin) aendern.senden("checkin", seite.warteCheckin)
            seite.warteCheckin = null
        }
        onFehler: { fenster.meldung(text); seite.warteCheckin = null }
    }

    // Check-in like the official app: a flexi pass needs the travel day; a
    // train in the country of residence needs an outbound/inbound journey.
    // Both are asked for first; today's choice is final on Eurail's side.
    function einchecken(f, leg) {
        var w = { tripId: f.id, legId: leg.id, "on": !leg.checkedIn }
        var p = seite.pass
        if (leg.checkedIn || !p) { aendern.senden("checkin", w); return }
        var heimat = R.imWohnland(leg, p)
        var heute = leg.date === Qt.formatDate(new Date(), "yyyy-MM-dd")
        var endgueltig = heute ? R.t("\n\nDa du heute fährst, lässt sich das danach nicht mehr ändern.", fenster.sprache) : ""
        if (!R.tagAktiv(p, leg.date)) {
            var d = pageStack.push(Qt.resolvedUrl("BestaetigungSeite.qml"), {
                titel: R.t("Reisetag aktivieren", fenster.sprache),
                nachricht: R.t("Für den ", fenster.sprache) + R.isoNachDatum(leg.date, fenster.sprache)
                           + R.t(" ist noch kein Reisetag aktiviert. Jetzt aktivieren und einchecken?", fenster.sprache)
                           + (heimat ? R.t(" (mit Ausreise/Einreise)", fenster.sprache) : "")
                           + (p.start ? "" : R.t("\n\nDer Pass wird dabei ab diesem Tag aktiviert (Beginn der Gültigkeit).", fenster.sprache)) + endgueltig,
                schalter: R.t("Dieser Reisetag enthält eine Fahrt aus dem oder ins Heimatland", fenster.sprache),
                schalterAn: heimat,
                // a pass that is not active yet starts on this day; the server wants the passport/ID number first
                feld: (!p.start && p.needPassport) ? R.t("Reisepass- oder Ausweisnummer", fenster.sprache) : "",
                feldHinweis: R.t("Wie in der offiziellen App: Vor der Aktivierung kommt die Nummer des Dokuments, mit dem du reist, auf den Pass. Der Schaffner kann sie mit dem Ausweis vergleichen.", fenster.sprache)
            })
            d.accepted.connect(function () {
                seite.warteCheckin = w
                var werte = { passId: p.id, date: leg.date, inout: d.schalterAn }
                if (d.feld !== "") werte.passport = d.feldText
                tagAn.senden("activate_day", werte)
            })
            return
        }
        if (heimat && !R.ausreiseAm(p, leg.date)) {
            var e = pageStack.push(Qt.resolvedUrl("BestaetigungSeite.qml"), {
                titel: R.t("Ausreise/Einreise verwenden?", fenster.sprache),
                nachricht: R.t("Dieser Zug fährt in deinem Wohnland. Dafür brauchst du eine Fahrt aus dem oder ins Heimatland (Ausreise/Einreise) für den ", fenster.sprache)
                           + R.isoNachDatum(leg.date, fenster.sprache) + R.t(".\n\nJetzt verwenden und einchecken?", fenster.sprache) + endgueltig
            })
            e.accepted.connect(function () {
                seite.warteCheckin = w
                tagAn.senden("activate_inout", { passId: p.id, date: leg.date })
            })
            return
        }
        aendern.senden("checkin", w)
    }

    SilicaListView {
        id: liste
        anchors.fill: parent
        model: seite.fahrten
        header: PageHeader { title: R.t("Meine Fahrten", fenster.sprache); description: tagAn.laeuft ? R.t("aktiviere Reisetag …", fenster.sprache) : "" }
        delegate: Column {
            id: fahrt
            width: liste.width
            property var f: modelData
            SectionHeader { text: R.datumText(f.date.split("-").reverse().map(Number), fenster.sprache) }
            ListItem {
                contentHeight: Theme.itemSizeSmall
                menu: ContextMenu {
                    MenuItem { text: R.t("Entfernen", fenster.sprache); onClicked: aendern.senden("trip_remove", { id: fahrt.f.id }) }
                }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    anchors.verticalCenter: parent.verticalCenter
                    truncationMode: TruncationMode.Fade
                    text: R.ortName({ name: fahrt.f.from }) + " → " + R.ortName({ name: fahrt.f.to })
                    color: Theme.highlightColor
                }
            }
            Repeater {
                model: fahrt.f.legs
                TextSwitch {
                    checked: modelData.checkedIn
                    automaticCheck: false
                    text: R.zeit([modelData.dep[0], modelData.dep[1], 0]) + " " + R.ortName({ name: modelData.from })
                          + " → " + R.zeit([modelData.arr[0], modelData.arr[1], 0]) + " " + R.ortName({ name: modelData.to })
                    description: R.zugName(modelData.train) + (modelData.checkedIn ? R.t(" · eingecheckt", fenster.sprache) : R.t(" · antippen zum Einchecken", fenster.sprache))
                    onClicked: seite.einchecken(fahrt.f, modelData)
                }
            }
        }
        ViewPlaceholder {
            enabled: seite.fahrten.length === 0 && !laden.laeuft
            text: R.t("Noch keine Fahrten", fenster.sprache)
            hintText: R.t("In einer Verbindung oben ziehen: „Zu meinen Fahrten“", fenster.sprache)
        }
        VerticalScrollDecorator { }
    }
}

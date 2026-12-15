import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// My Trip: journeys added to the pass; check in to each train on board.
// A flexi pass needs the travel day: offered (with confirmation) on check-in.
Page {
    id: seite
    tools: Zurueck { }
    property variant pass
    property variant fahrten: []
    property variant warteCheckin: null
    Component.onCompleted: laden.senden("trips", {})
    Anfrage { id: laden; ziel: Pass; onFertig: seite.fahrten = daten.trips }
    Anfrage { id: aendern; ziel: Pass; onFertig: seite.fahrten = daten.trips; onFehler: fenster.meldung(text) }
    Anfrage {
        id: tagAn
        ziel: Pass
        onFertig: { seite.pass = daten; if (seite.warteCheckin) aendern.senden("checkin", seite.warteCheckin); seite.warteCheckin = null }
        onFehler: { fenster.meldung(text); seite.warteCheckin = null }
    }
    Frage { id: frage }
    // passport/ID number first, as its own step (see Eingabe.qml)
    Eingabe { id: eingabe; onEingegeben: nummer.senden("passport", { passId: seite.pass.id, passport: text }) }
    Anfrage {
        id: nummer
        ziel: Pass
        onFertig: { seite.pass = daten; fenster.meldung(R.t("Nummer gespeichert. Tippe den Schalter noch einmal an.", fenster.sprache)) }
        onFehler: fenster.meldung(text)
    }
    // Check-in like the official app: a flexi pass needs the travel day; a
    // train in the country of residence needs an outbound/inbound journey.
    Timer { id: spaeter; interval: 350; property variant aktion: null; onTriggered: if (aktion) aktion() }
    function einchecken(f, leg) {
        var w = { tripId: f.id, legId: leg.id, "on": !leg.checkedIn }
        var p = seite.pass
        if (leg.checkedIn || !p) { aendern.senden("checkin", w); return }
        var heimat = R.imWohnland(leg, p)
        var heute = leg.date === Qt.formatDate(new Date(), "yyyy-MM-dd")
        var endgueltig = heute ? R.t("\n\nDa du heute fährst, lässt sich das danach nicht mehr ändern.", fenster.sprache) : ""
        if (!R.tagAktiv(p, leg.date)) {
            // a pass that is not active yet starts on this day (pass service)
            var passStart = p.start ? "" : R.t("\n\nDer Pass wird dabei ab diesem Tag aktiviert (Beginn der Gültigkeit).", fenster.sprache)
            if (!p.start && p.needPassport) {
                eingabe.fragen(R.t("Reisepass- oder Ausweisnummer", fenster.sprache), R.t("Wie in der offiziellen App: Vor der Aktivierung kommt die Nummer des Dokuments, mit dem du reist, auf den Pass. Der Schaffner kann sie mit dem Ausweis vergleichen.", fenster.sprache))
                return
            }
            var tagFragen = function (io) {
                frage.stellen(R.t("Reisetag aktivieren", fenster.sprache),
                              R.t("Für den ", fenster.sprache) + R.isoNachDatum(leg.date, fenster.sprache)
                              + R.t(" ist noch kein Reisetag aktiviert. Jetzt aktivieren und einchecken?", fenster.sprache)
                              + (io ? R.t(" (mit Ausreise/Einreise)", fenster.sprache) : "") + passStart + endgueltig,
                              function () { seite.warteCheckin = w; tagAn.senden("activate_day", { passId: p.id, date: leg.date, inout: io }) })
            }
            frage.jaNein(R.t("Heimatland-Fahrten", fenster.sprache),
                         R.t("Enthält dieser Reisetag eine Fahrt aus dem oder ins Heimatland?", fenster.sprache),
                         function (ja) { spaeter.aktion = function () { tagFragen(ja) }; spaeter.start() })
            return
        }
        if (heimat && !R.ausreiseAm(p, leg.date)) {
            frage.stellen(R.t("Ausreise/Einreise verwenden?", fenster.sprache),
                          R.t("Dieser Zug fährt in deinem Wohnland. Dafür brauchst du eine Fahrt aus dem oder ins Heimatland (Ausreise/Einreise) für den ", fenster.sprache)
                          + R.isoNachDatum(leg.date, fenster.sprache) + R.t(".\n\nJetzt verwenden und einchecken?", fenster.sprache) + endgueltig,
                          function () { seite.warteCheckin = w; tagAn.senden("activate_inout", { passId: p.id, date: leg.date }) })
            return
        }
        aendern.senden("checkin", w)
    }
    Kopf { id: kopf; titel: R.t("Meine Fahrten", fenster.sprache); laedt: laden.laeuft || aendern.laeuft || tagAn.laeuft }
    Flickable {
        id: fl
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: spalte.height + 24
        clip: true
        Column {
            id: spalte
            width: parent.width
            Repeater {
                model: seite.fahrten
                Column {
                    id: fahrt
                    width: spalte.width
                    property variant f: modelData
                    Item {
                        width: parent.width
                        height: 72
                        Rectangle { anchors.fill: parent; color: "#33fdb924"; visible: mk.pressed }
                        Column {
                            x: 16
                            width: parent.width - 32
                            anchors.verticalCenter: parent.verticalCenter
                            Label { text: R.datumText(fahrt.f.date.split("-").reverse().map(Number), fenster.sprache); font.pixelSize: 18; color: "#8c8c8c" }
                            Label { width: parent.width; text: R.ortName({ name: fahrt.f.from }) + " → " + R.ortName({ name: fahrt.f.to }); color: "#fdb924"; elide: Text.ElideRight }
                        }
                        MouseArea {
                            id: mk
                            anchors.fill: parent
                            onPressAndHold: frage.stellen(R.t("Fahrt entfernen", fenster.sprache), R.t("Diese Fahrt aus „Meine Fahrten“ entfernen?", fenster.sprache),
                                                          function () { aendern.senden("trip_remove", { id: fahrt.f.id }) })
                        }
                    }
                    Repeater {
                        model: fahrt.f.legs
                        Item {
                            width: fahrt.width
                            height: 88
                            Column {
                                anchors { left: parent.left; leftMargin: 32; right: sw.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                Label {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    font.pixelSize: 22
                                    text: R.zeit([modelData.dep[0], modelData.dep[1], 0]) + " " + R.ortName({ name: modelData.from })
                                          + " → " + R.zeit([modelData.arr[0], modelData.arr[1], 0]) + " " + R.ortName({ name: modelData.to })
                                }
                                Label { text: R.zugName(modelData.train) + (modelData.checkedIn ? R.t(" · eingecheckt", fenster.sprache) : ""); font.pixelSize: 18; color: "#8c8c8c" }
                            }
                            Switch {
                                id: sw
                                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                checked: modelData.checkedIn
                                // the switch only shows the state; the click decides
                                MouseArea { anchors.fill: parent; onClicked: seite.einchecken(fahrt.f, modelData) }
                            }
                        }
                    }
                }
            }
            Label {
                x: 16
                width: parent.width - 32
                visible: seite.fahrten.length === 0 && !laden.laeuft
                wrapMode: Text.WordWrap
                font.pixelSize: 24
                color: "#8c8c8c"
                text: R.t("\nNoch keine Fahrten. In einer Verbindung unten „Zu meinen Fahrten“ tippen.\n\nGedrückt halten entfernt eine Fahrt.", fenster.sprache)
            }
        }
    }
    ScrollDecorator { flickableItem: fl }
}

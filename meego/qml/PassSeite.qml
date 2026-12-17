import QtQuick 1.1
import com.nokia.meego 1.1
import com.nokia.extras 1.1
import "rp.js" as R

// My pass: passes on this phone, travel days, home country trips.
// Every change on the server asks first.
Page {
    id: seite
    tools: ToolBarLayout {
        ToolIcon { iconId: "toolbar-back"; onClicked: pageStack.pop() }
        ToolIcon { iconId: "toolbar-refresh"; enabled: seite.passes.length > 0 && !neu.laeuft; onClicked: neu.senden("refresh", {}) }
        ToolIcon { iconId: "toolbar-view-menu"; onClicked: menue.open() }
    }
    property variant passes: []
    property string fehler: ""

    Component.onCompleted: st.senden("status", {})
    Anfrage {
        id: st
        ziel: Pass
        onFertig: { seite.passes = daten.passes; if (daten.passes.length > 0 && daten.age > 6 * 3600) neu.senden("refresh", {}) }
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
            var l = []
            for (var i = 0; i < seite.passes.length; ++i) l.push(seite.passes[i].id === daten.id ? daten : seite.passes[i])
            seite.passes = l
            fenster.meldung(R.t("Erledigt.", fenster.sprache))
        }
        onFehler: fenster.meldung(text)
    }
    Frage { id: frage }
    // the server wants the traveller's passport/ID number before activation:
    // stored on the pass in its own step, then "Pass aktivieren" as before
    property string nummerPass: ""
    function nummerFragen(id) {
        seite.nummerPass = id
        eingabe.fragen(R.t("Reisepass- oder Ausweisnummer", fenster.sprache), R.t("Wie in der offiziellen App: Vor der Aktivierung kommt die Nummer des Dokuments, mit dem du reist, auf den Pass. Der Schaffner kann sie mit dem Ausweis vergleichen.", fenster.sprache))
    }
    Eingabe { id: eingabe; onEingegeben: nummer.senden("passport", { passId: seite.nummerPass, passport: text }) }
    Anfrage {
        id: nummer
        ziel: Pass
        onFertig: {
            var l = []
            for (var i = 0; i < seite.passes.length; ++i) l.push(seite.passes[i].id === daten.id ? daten : seite.passes[i])
            seite.passes = l
            fenster.meldung(R.t("Nummer gespeichert. Jetzt kannst du den Pass aktivieren.", fenster.sprache))
        }
        onFehler: fenster.meldung(text)
    }

    // date picker -> confirmation -> command
    property variant warte: null
    function mitDatum(titel, text, befehl, werte) {
        seite.warte = { titel: titel, text: text, befehl: befehl, werte: werte }
        var h = new Date()
        datum.year = h.getFullYear(); datum.month = h.getMonth() + 1; datum.day = h.getDate()
        datum.open()
    }
    DatePickerDialog {
        id: datum
        titleText: R.t("Datum", fenster.sprache)
        acceptButtonText: R.t("Weiter", fenster.sprache)
        rejectButtonText: R.t("Abbrechen", fenster.sprache)
        onAccepted: {
            var tag = year + "-" + R.zwei(month) + "-" + R.zwei(day)
            var w = seite.warte
            var werte = w.werte
            werte.date = tag
            var bestaetigen = function () {
                frage.stellen(w.titel, w.text.replace("%D", R.isoNachDatum(tag, fenster.sprache)), function () { aendern.senden(w.befehl, werte) })
            }
            // A day activated here never takes an outbound/inbound journey:
            // that is added only when a train in the country of residence is
            // checked in (Meine Fahrten), as in the official app. Asking here
            // used up journeys by mistake.
            if (w.befehl === "activate_day") werte.inout = false
            bestaetigen()
        }
    }
    // Give back a travel day or home country trip. Eurail only allows it for
    // days that have not begun (INBOUND_OUTBOUND_DATE_IN_THE_PAST_OR_TODAY).
    function zuruecknehmen(titel, tag, befehl, werte) {
        if (!tag || tag <= Qt.formatDate(new Date(), "yyyy-MM-dd")) {
            fenster.meldung(R.t("Heute oder früher lässt sich das nicht mehr zurücknehmen.", fenster.sprache))
            return
        }
        frage.stellen(titel, R.isoNachDatum(tag, fenster.sprache) + R.t(" zurücknehmen? Er wird wieder frei.", fenster.sprache),
                      function () { aendern.senden(befehl, werte) })
    }
    // a QueryDialog cannot reopen while closing: run the next step a moment later
    Spaeter { id: spaeter }
    function anzahl(a) {
        if (a === undefined || a === null) return ""
        if (typeof a === "object") return a.amount !== undefined ? a.amount : ""
        return a
    }

    Menu {
        id: menue
        MenuLayout {
            MenuItem { text: R.t("Pass hinzufügen", fenster.sprache); onClicked: pageStack.push(Qt.resolvedUrl("PassHinzufuegenSeite.qml"), { liste: seite }) }
            MenuItem { text: R.t("Meine Fahrten", fenster.sprache); enabled: seite.passes.length > 0; onClicked: pageStack.push(Qt.resolvedUrl("FahrtenSeite.qml"), { pass: seite.passes[0] }) }
        }
    }
    Kopf { id: kopf; titel: R.t("Mein Pass", fenster.sprache); untertitel: seite.fehler; laedt: neu.laeuft || aendern.laeuft }
    Flickable {
        id: fl
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: spalte.height + 24
        clip: true
        Column {
            id: spalte
            width: parent.width
            Repeater {
                model: seite.passes
                Column {
                    id: karte
                    width: spalte.width
                    property variant p: modelData
                    property bool aktiviert: !!p.start
                    Item { width: 1; height: 12 }
                    Label { x: 16; width: parent.width - 32; text: p.name || "Interrail Pass"; font.pixelSize: 30; color: "#fdb924"; wrapMode: Text.WordWrap }
                    Zeile { titel: R.t("Passnummer", fenster.sprache); wert: p.passNumber || "" }
                    Zeile {
                        visible: !karte.aktiviert
                        titel: R.t("Reisepass- oder Ausweisnummer", fenster.sprache)
                        wert: karte.p.needPassport ? R.t("fehlt – antippen", fenster.sprache) : R.t("hinterlegt", fenster.sprache)
                        onClicked: seite.nummerFragen(karte.p.id)
                    }
                    Zeile {
                        titel: R.t("Reisende", fenster.sprache)
                        wert: { var l = []; for (var i = 0; p.travellers && i < p.travellers.length; ++i) l.push(p.travellers[i].first + " " + p.travellers[i].last); return l.join(", ") }
                    }
                    Zeile {
                        titel: R.t("Gültig", fenster.sprache)
                        wert: karte.aktiviert ? R.isoNachDatum(p.start, fenster.sprache) + " – " + R.isoNachDatum(p.end, fenster.sprache)
                                              : R.t("noch nicht aktiviert", fenster.sprache) + (p.expiry ? R.t(" (bis ", fenster.sprache) + R.isoNachDatum(p.expiry, fenster.sprache) + ")" : "")
                    }
                    Zeile {
                        visible: seite.anzahl(p.amount) !== ""
                        titel: R.t("Reisetage", fenster.sprache)
                        wert: (p.travels ? p.travels.length : 0) + R.t(" von ", fenster.sprache) + seite.anzahl(p.amount) + R.t(" genutzt", fenster.sprache)
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !karte.aktiviert
                        text: R.t("Pass aktivieren …", fenster.sprache)
                        onClicked: if (karte.p.needPassport) seite.nummerFragen(karte.p.id)
                                   else seite.mitDatum(R.t("Pass aktivieren", fenster.sprache), R.t("Erster Gültigkeitstag: %D.\n\nAb diesem Tag läuft die Gültigkeit des Passes.", fenster.sprache),
                                                       "activate_pass", { passId: karte.p.id })
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: karte.aktiviert
                        text: R.t("Reisetag aktivieren …", fenster.sprache)
                        onClicked: seite.mitDatum(R.t("Reisetag aktivieren", fenster.sprache), R.t("Reisetag %D aktivieren?\n\nDer Tag zählt dann als einer deiner Reisetage.", fenster.sprache),
                                                  "activate_day", { passId: karte.p.id, inout: false })
                    }
                    Item { width: 1; height: 8 }
                    Repeater {
                        model: karte.p.travels ? karte.p.travels : []
                        Zeile {
                            titel: R.t("Reisetag", fenster.sprache)
                            wert: R.isoNachDatum(modelData.date, fenster.sprache) + (modelData.ticket ? R.t("  · Ticket zeigen", fenster.sprache) : "")
                            onClicked: pageStack.push(Qt.resolvedUrl("TicketSeite.qml"), { pass: karte.p, reise: modelData })
                            // like the official app: a day that has not begun can be given back
                            onPressAndHold: seite.zuruecknehmen(R.t("Reisetag zurücknehmen", fenster.sprache), modelData.date,
                                                                "deactivate_day", { passId: karte.p.id, travelId: modelData.id })
                        }
                    }
                    Label { x: 16; visible: karte.aktiviert; text: R.t("Heimatland-Fahrten (Ausreise/Einreise)", fenster.sprache) + (karte.p.inout && karte.p.inout.length > 0 ? ": " + R.ausreisenText(karte.p, fenster.sprache) : ""); color: "#fdb924"; font.pixelSize: 20; height: 40; verticalAlignment: Text.AlignBottom }
                    Repeater {
                        model: karte.p.inout ? karte.p.inout : []
                        Zeile {
                            titel: R.t("Heimatland-Fahrt", fenster.sprache)
                            wert: modelData.date ? R.isoNachDatum(modelData.date, fenster.sprache) : R.t("frei", fenster.sprache)
                            onPressAndHold: if (modelData.date) seite.zuruecknehmen(R.t("Heimatland-Fahrt zurücknehmen", fenster.sprache), modelData.date,
                                                                                    "deactivate_inout", { passId: karte.p.id, inoutId: modelData.id })
                        }
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: karte.aktiviert
                        text: R.t("Heimatland-Fahrt …", fenster.sprache)
                        onClicked: seite.mitDatum(R.t("Heimatland-Fahrt", fenster.sprache),
                                                  R.t("Fahrt aus dem oder ins Heimatland am ", fenster.sprache) + "%D" + R.t(" verwenden?\n\nWie viele solcher Fahrten dein Pass enthält, legt Eurail fest (siehe Mein Pass).", fenster.sprache),
                                                  "activate_inout", { passId: karte.p.id })
                    }
                }
            }
            Label {
                x: 16
                width: parent.width - 32
                visible: seite.passes.length === 0 && !st.laeuft
                wrapMode: Text.WordWrap
                font.pixelSize: 26
                color: "#8c8c8c"
                text: R.t("\nNoch kein Pass auf diesem Telefon.\n\nMenü → „Pass hinzufügen“.", fenster.sprache)
            }
        }
    }
    ScrollDecorator { flickableItem: fl }
}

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
        onFertig: { seite.passes = daten.passes; if (daten.passes.length > 0) neu.senden("refresh", {}) }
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
            var l = []
            for (var i = 0; i < seite.passes.length; ++i) l.push(seite.passes[i].id === daten.id ? daten : seite.passes[i])
            seite.passes = l
            fenster.meldung("Erledigt.")
        }
        onFehler: fenster.meldung(text)
    }
    Frage { id: frage }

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
        titleText: "Datum"
        acceptButtonText: "Weiter"
        rejectButtonText: "Abbrechen"
        onAccepted: {
            var tag = year + "-" + R.zwei(month) + "-" + R.zwei(day)
            var w = seite.warte
            var werte = w.werte
            werte.date = tag
            frage.stellen(w.titel, w.text.replace("%D", R.isoNachDatum(tag)), function () { aendern.senden(w.befehl, werte) })
        }
    }
    function anzahl(a) {
        if (a === undefined || a === null) return ""
        if (typeof a === "object") return a.amount !== undefined ? a.amount : ""
        return a
    }

    Menu {
        id: menue
        MenuLayout {
            MenuItem { text: "Pass hinzufügen"; onClicked: pageStack.push(Qt.resolvedUrl("PassHinzufuegenSeite.qml"), { liste: seite }) }
            MenuItem { text: "Meine Fahrten"; enabled: seite.passes.length > 0; onClicked: pageStack.push(Qt.resolvedUrl("FahrtenSeite.qml"), { pass: seite.passes[0] }) }
        }
    }
    Kopf { id: kopf; titel: "Mein Pass"; untertitel: seite.fehler; laedt: neu.laeuft || aendern.laeuft }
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
                    Zeile { titel: "Passnummer"; wert: p.passNumber || "" }
                    Zeile {
                        titel: "Reisende"
                        wert: { var l = []; for (var i = 0; p.travellers && i < p.travellers.length; ++i) l.push(p.travellers[i].first + " " + p.travellers[i].last); return l.join(", ") }
                    }
                    Zeile {
                        titel: "Gültig"
                        wert: karte.aktiviert ? R.isoNachDatum(p.start) + " – " + R.isoNachDatum(p.end)
                                              : "noch nicht aktiviert" + (p.expiry ? " (bis " + R.isoNachDatum(p.expiry) + ")" : "")
                    }
                    Zeile {
                        visible: seite.anzahl(p.amount) !== ""
                        titel: "Reisetage"
                        wert: (p.travels ? p.travels.length : 0) + " von " + seite.anzahl(p.amount) + " genutzt"
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !karte.aktiviert
                        text: "Pass aktivieren …"
                        onClicked: seite.mitDatum("Pass aktivieren", "Erster Gültigkeitstag: %D.\n\nAb diesem Tag läuft die Gültigkeit des Passes.",
                                                  "activate_pass", { passId: karte.p.id })
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: karte.aktiviert
                        text: "Reisetag aktivieren …"
                        onClicked: seite.mitDatum("Reisetag aktivieren", "Reisetag %D aktivieren?\n\nDer Tag zählt dann als einer deiner Reisetage.",
                                                  "activate_day", { passId: karte.p.id, inout: false })
                    }
                    Item { width: 1; height: 8 }
                    Repeater {
                        model: karte.p.travels ? karte.p.travels : []
                        Zeile {
                            titel: "Reisetag"
                            wert: R.isoNachDatum(modelData.date) + (modelData.ticket ? "  · Ticket zeigen" : "")
                            onClicked: pageStack.push(Qt.resolvedUrl("TicketSeite.qml"), { pass: karte.p, reise: modelData })
                        }
                    }
                    Label { x: 16; visible: karte.aktiviert; text: "Heimatland-Fahrten"; color: "#fdb924"; font.pixelSize: 20; height: 40; verticalAlignment: Text.AlignBottom }
                    Repeater {
                        model: karte.p.inout ? karte.p.inout : []
                        Label { x: 16; text: modelData.date ? R.isoNachDatum(modelData.date) : "frei"; color: "#8c8c8c" }
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: karte.aktiviert
                        text: "Heimatland-Fahrt …"
                        onClicked: seite.mitDatum("Heimatland-Fahrt",
                                                  "Fahrt aus dem oder ins Heimatland am %D eintragen?\n\nDer Pass enthält zwei solche Fahrten; bei einem Flexi-Pass braucht jede einen Reisetag.",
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
                text: "\nNoch kein Pass auf diesem Telefon.\n\nMenü → „Pass hinzufügen“."
            }
        }
    }
    ScrollDecorator { flickableItem: fl }
}

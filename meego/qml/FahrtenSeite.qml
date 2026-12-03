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
    function tagAktiv(d) {
        var t = seite.pass && seite.pass.travels ? seite.pass.travels : []
        for (var i = 0; i < t.length; ++i) if (t[i].date === d) return true
        return false
    }
    function einchecken(f, leg) {
        var w = { tripId: f.id, legId: leg.id, on: !leg.checkedIn }
        if (leg.checkedIn || !seite.pass || !seite.pass.start || tagAktiv(leg.date)) { aendern.senden("checkin", w); return }
        frage.stellen("Reisetag aktivieren",
                      "Für den " + R.isoNachDatum(leg.date) + " ist noch kein Reisetag aktiviert. Jetzt aktivieren und einchecken?\n\nDer Tag zählt dann als einer deiner Reisetage.",
                      function () { seite.warteCheckin = w; tagAn.senden("activate_day", { passId: seite.pass.id, date: leg.date, inout: false }) })
    }
    Kopf { id: kopf; titel: "Meine Fahrten"; laedt: laden.laeuft || aendern.laeuft || tagAn.laeuft }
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
                            Label { text: R.datumText(fahrt.f.date.split("-").reverse().map(Number)); font.pixelSize: 18; color: "#8c8c8c" }
                            Label { width: parent.width; text: R.ortName({ name: fahrt.f.from }) + " → " + R.ortName({ name: fahrt.f.to }); color: "#fdb924"; elide: Text.ElideRight }
                        }
                        MouseArea {
                            id: mk
                            anchors.fill: parent
                            onPressAndHold: frage.stellen("Fahrt entfernen", "Diese Fahrt aus „Meine Fahrten“ entfernen?",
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
                                Label { text: R.zugName(modelData.train) + (modelData.checkedIn ? " · eingecheckt" : ""); font.pixelSize: 18; color: "#8c8c8c" }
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
                text: "\nNoch keine Fahrten. In einer Verbindung unten „Zu meinen Fahrten“ tippen.\n\nGedrückt halten entfernt eine Fahrt."
            }
        }
    }
    ScrollDecorator { flickableItem: fl }
}

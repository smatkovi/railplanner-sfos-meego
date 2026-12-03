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

    function tagAktiv(datum) {
        var t = seite.pass ? (seite.pass.travels || []) : []
        for (var i = 0; i < t.length; ++i) if (t[i].date === datum) return true
        return false
    }
    function einchecken(f, leg) {
        var w = { tripId: f.id, legId: leg.id, "on": !leg.checkedIn }
        if (leg.checkedIn || !seite.pass || !seite.pass.start || tagAktiv(leg.date)) {
            aendern.senden("checkin", w)
            return
        }
        var d = pageStack.push(Qt.resolvedUrl("BestaetigungSeite.qml"), {
            titel: R.t("Reisetag aktivieren", fenster.sprache),
            nachricht: R.t("Für den ", fenster.sprache) + R.isoNachDatum(leg.date, fenster.sprache) + R.t(" ist noch kein Reisetag aktiviert. ", fenster.sprache)
                       + R.t("Jetzt aktivieren und einchecken?\n\nDer Tag zählt dann als einer deiner Reisetage.", fenster.sprache)
        })
        d.accepted.connect(function () {
            seite.warteCheckin = w
            tagAn.senden("activate_day", { passId: seite.pass.id, date: leg.date, inout: false })
        })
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

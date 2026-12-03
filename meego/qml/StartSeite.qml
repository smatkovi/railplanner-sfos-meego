import QtQuick 1.1
import com.nokia.meego 1.1
import com.nokia.extras 1.1
import "rp.js" as R

// Search form: from / to / via, date and time, filters as in Rail Planner.
Page {
    id: seite
    tools: werkzeug
    property variant von: null
    property variant nach: null
    property variant ueber: null
    property variant wann: new Date()
    property bool ankunft: false
    property int umstieg: 0
    property variant umstiegWerte: [0, 10, 20, 30, 45, 60]

    property string ziel: ""        // which field the station page fills
    function ort(titel, feld) {
        seite.ziel = feld
        var p = pageStack.push(Qt.resolvedUrl("OrtSeite.qml"), { titel: titel })
        p.gewaehlt.connect(seite.gewaehlt)
    }
    function gewaehlt(o) {
        if (ziel === "von") von = o
        else if (ziel === "nach") nach = o
        else ueber = o
    }
    function suchen() {
        var w = {
            from: von.id, to: nach.id, via: ueber ? ueber.id : 0,
            date: R.datumKern(wann), time: R.zeitKern(wann), arrive: ankunft,
            direct: direkt.checked, maxone: einmal.checked, night: nacht.checked,
            bike: rad.checked, noresv: ohneRes.checked, pass: passNetz.checked,
            change: umstiegWerte[umstieg]
        }
        pageStack.push(Qt.resolvedUrl("ErgebnisSeite.qml"), { anfrage: w, von: von, nach: nach })
    }

    Anfrage {
        id: zuletzt
        onFertig: {
            var l = daten.stations
            if (!seite.von && l.length > 1) seite.von = l[1]
            if (!seite.nach && l.length > 0) seite.nach = l[0]
        }
    }
    Component.onCompleted: zuletzt.senden("recent", {})

    Kopf {
        id: kopf
        titel: "Offline Rail"
        untertitel: fenster.bereit ? R.t("offline", fenster.sprache) : (fenster.laedt ? R.t("Fahrplan wird geladen …", fenster.sprache) : "")
        laedt: fenster.laedt
    }
    Flickable {
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: spalte.height + 32
        clip: true
        Column {
            id: spalte
            width: parent.width
            Zeile { titel: R.t("Von", fenster.sprache); wert: seite.von ? R.ortName(seite.von) : R.t("Bahnhof wählen", fenster.sprache); onClicked: seite.ort(R.t("Von", fenster.sprache), "von") }
            Zeile { titel: R.t("Nach", fenster.sprache); wert: seite.nach ? R.ortName(seite.nach) : R.t("Bahnhof wählen", fenster.sprache); onClicked: seite.ort(R.t("Nach", fenster.sprache), "nach") }
            Zeile {
                titel: seite.ueber ? R.t("Über (gedrückt halten: entfernen)", fenster.sprache) : R.t("Über", fenster.sprache)
                wert: seite.ueber ? R.ortName(seite.ueber) : "—"
                onClicked: seite.ort(R.t("Über", fenster.sprache), "ueber")
                onPressAndHold: seite.ueber = null
            }
            Zeile {
                titel: seite.ankunft ? R.t("Ankunft", fenster.sprache) : R.t("Abfahrt", fenster.sprache)
                wert: R.datumKurz(seite.wann, fenster.sprache) + ", " + R.zeit([seite.wann.getHours(), seite.wann.getMinutes(), 0])
                onClicked: datum.open()
                onPressAndHold: seite.wann = new Date()
            }
            ButtonRow {
                width: parent.width - 32
                x: 16
                Button { text: R.t("Abfahrt", fenster.sprache); checked: !seite.ankunft; onClicked: seite.ankunft = false }
                Button { text: R.t("Ankunft", fenster.sprache); checked: seite.ankunft; onClicked: seite.ankunft = true }
            }
            Item { width: 1; height: 16 }
            Schalter { id: direkt; text: R.t("Nur Direktverbindungen", fenster.sprache) }
            Schalter { id: einmal; text: R.t("Höchstens ein Umstieg", fenster.sprache) }
            Schalter { id: nacht; text: R.t("Nur Nachtzüge", fenster.sprache) }
            Schalter { id: rad; text: R.t("Fahrradmitnahme", fenster.sprache) }
            Schalter { id: ohneRes; text: R.t("Ohne Reservierungspflicht", fenster.sprache) }
            Schalter { id: passNetz; text: R.t("Nur im Pass-Netz", fenster.sprache) }
            Zeile {
                titel: R.t("Umstiegszeit mindestens", fenster.sprache)
                wert: seite.umstieg === 0 ? R.t("normal", fenster.sprache) : seite.umstiegWerte[seite.umstieg] + " min"
                onClicked: seite.umstieg = (seite.umstieg + 1) % seite.umstiegWerte.length
            }
            Item { width: 1; height: 24 }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: R.t("Verbindungen suchen", fenster.sprache)
                enabled: !!seite.von && !!seite.nach && fenster.status && fenster.status.data
                onClicked: seite.suchen()
            }
        }
    }

    DatePickerDialog {
        id: datum
        titleText: R.t("Datum", fenster.sprache)
        acceptButtonText: R.t("Weiter", fenster.sprache)
        rejectButtonText: R.t("Abbrechen", fenster.sprache)
        onAccepted: {
            var n = new Date(seite.wann)
            n.setFullYear(year, month - 1, day)
            seite.wann = n
            uhr.hour = n.getHours()
            uhr.minute = n.getMinutes()
            uhr.open()
        }
        Component.onCompleted: { year = seite.wann.getFullYear(); month = seite.wann.getMonth() + 1; day = seite.wann.getDate() }
    }
    TimePickerDialog {
        id: uhr
        titleText: R.t("Uhrzeit", fenster.sprache)
        fields: DateTime.Hours | DateTime.Minutes
        hourMode: DateTime.TwentyFourHours
        acceptButtonText: R.t("OK", fenster.sprache)
        rejectButtonText: R.t("Abbrechen", fenster.sprache)
        onAccepted: {
            var n = new Date(seite.wann)
            n.setHours(hour, minute, 0, 0)
            seite.wann = n
        }
    }

    ToolBarLayout {
        id: werkzeug
        ToolIcon {
            iconId: "toolbar-refresh"
            onClicked: { var t = seite.von; seite.von = seite.nach; seite.nach = t }
        }
        ToolIcon { iconId: "toolbar-view-menu"; onClicked: menue.open() }
    }
    Menu {
        id: menue
        MenuLayout {
            MenuItem { text: R.t("Mein Pass", fenster.sprache); onClicked: pageStack.push(Qt.resolvedUrl("PassSeite.qml")) }
            MenuItem { text: R.t("Einstellungen", fenster.sprache); onClicked: pageStack.push(Qt.resolvedUrl("InfoSeite.qml")) }
            MenuItem { text: R.t("Von und Nach tauschen", fenster.sprache); onClicked: { var t = seite.von; seite.von = seite.nach; seite.nach = t } }
        }
    }
}

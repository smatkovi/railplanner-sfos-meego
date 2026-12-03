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
        untertitel: fenster.bereit ? "offline" : (fenster.laedt ? "Fahrplan wird geladen …" : "")
        laedt: fenster.laedt
    }
    Flickable {
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: spalte.height + 32
        clip: true
        Column {
            id: spalte
            width: parent.width
            Zeile { titel: "Von"; wert: seite.von ? R.ortName(seite.von) : "Bahnhof wählen"; onClicked: seite.ort("Von", "von") }
            Zeile { titel: "Nach"; wert: seite.nach ? R.ortName(seite.nach) : "Bahnhof wählen"; onClicked: seite.ort("Nach", "nach") }
            Zeile {
                titel: seite.ueber ? "Über (gedrückt halten: entfernen)" : "Über"
                wert: seite.ueber ? R.ortName(seite.ueber) : "—"
                onClicked: seite.ort("Über", "ueber")
                onPressAndHold: seite.ueber = null
            }
            Zeile {
                titel: seite.ankunft ? "Ankunft" : "Abfahrt"
                wert: R.datumKurz(seite.wann) + ", " + R.zeit([seite.wann.getHours(), seite.wann.getMinutes(), 0])
                onClicked: datum.open()
                onPressAndHold: seite.wann = new Date()
            }
            ButtonRow {
                width: parent.width - 32
                x: 16
                Button { text: "Abfahrt"; checked: !seite.ankunft; onClicked: seite.ankunft = false }
                Button { text: "Ankunft"; checked: seite.ankunft; onClicked: seite.ankunft = true }
            }
            Item { width: 1; height: 16 }
            Schalter { id: direkt; text: "Nur Direktverbindungen" }
            Schalter { id: einmal; text: "Höchstens ein Umstieg" }
            Schalter { id: nacht; text: "Nur Nachtzüge" }
            Schalter { id: rad; text: "Fahrradmitnahme" }
            Schalter { id: ohneRes; text: "Ohne Reservierungspflicht" }
            Schalter { id: passNetz; text: "Nur im Pass-Netz" }
            Zeile {
                titel: "Umstiegszeit mindestens"
                wert: seite.umstieg === 0 ? "normal" : seite.umstiegWerte[seite.umstieg] + " min"
                onClicked: seite.umstieg = (seite.umstieg + 1) % seite.umstiegWerte.length
            }
            Item { width: 1; height: 24 }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Verbindungen suchen"
                enabled: !!seite.von && !!seite.nach && fenster.status && fenster.status.data
                onClicked: seite.suchen()
            }
        }
    }

    DatePickerDialog {
        id: datum
        titleText: "Datum"
        acceptButtonText: "Weiter"
        rejectButtonText: "Abbrechen"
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
        titleText: "Uhrzeit"
        fields: DateTime.Hours | DateTime.Minutes
        hourMode: DateTime.TwentyFourHours
        acceptButtonText: "OK"
        rejectButtonText: "Abbrechen"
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
            MenuItem { text: "Mein Pass"; onClicked: pageStack.push(Qt.resolvedUrl("PassSeite.qml")) }
            MenuItem { text: "Fahrplan"; onClicked: pageStack.push(Qt.resolvedUrl("InfoSeite.qml")) }
            MenuItem { text: "Von und Nach tauschen"; onClicked: { var t = seite.von; seite.von = seite.nach; seite.nach = t } }
        }
    }
}

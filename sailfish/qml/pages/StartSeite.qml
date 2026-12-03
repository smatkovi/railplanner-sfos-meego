import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"
import "../rp.js" as R

// Search form: from / to / via, date and time, filters as in Rail Planner.
Page {
    id: seite
    property var von: null
    property var nach: null
    property var ueber: null
    property date wann: new Date()
    property bool ankunft: false

    function ort(titel, setzen) {
        var p = pageStack.push(Qt.resolvedUrl("OrtSeite.qml"), { titel: titel })
        p.gewaehlt.connect(setzen)
    }
    function suchen() {
        var w = {
            from: von.id, to: nach.id, via: ueber ? ueber.id : 0,
            date: R.datumKern(wann), time: R.zeitKern(wann), arrive: ankunft,
            direct: direkt.checked, maxone: einmal.checked, night: nacht.checked,
            bike: rad.checked, noresv: ohneRes.checked, pass: passNetz.checked,
            change: [0, 10, 20, 30, 45, 60][umstieg.currentIndex]
        }
        pageStack.push(Qt.resolvedUrl("ErgebnisSeite.qml"), { anfrage: w, von: von, nach: nach })
    }

    // Prefill from the two most recently used stations.
    Anfrage {
        id: zuletzt
        onFertig: {
            var l = daten.stations
            if (!seite.von && l.length > 1) seite.von = l[1]
            if (!seite.nach && l.length > 0) seite.nach = l[0]
        }
    }
    Component.onCompleted: zuletzt.senden("recent", {})

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: spalte.height + Theme.paddingLarge
        PullDownMenu {
            MenuItem { text: "Fahrplan"; onClicked: pageStack.push(Qt.resolvedUrl("InfoSeite.qml")) }
            MenuItem { text: "Mein Pass"; onClicked: pageStack.push(Qt.resolvedUrl("PassSeite.qml")) }
            MenuItem {
                text: "Tauschen"
                onClicked: { var t = seite.von; seite.von = seite.nach; seite.nach = t }
            }
        }
        Column {
            id: spalte
            width: parent.width
            PageHeader { title: "Offline Rail"; description: fenster.bereit ? "offline" : "Fahrplan wird geladen …" }
            ValueButton {
                label: "Von"
                value: seite.von ? R.ortName(seite.von) : "Bahnhof wählen"
                onClicked: seite.ort("Von", function (o) { seite.von = o })
            }
            ValueButton {
                label: "Nach"
                value: seite.nach ? R.ortName(seite.nach) : "Bahnhof wählen"
                onClicked: seite.ort("Nach", function (o) { seite.nach = o })
            }
            ValueButton {
                label: "Über"
                value: seite.ueber ? R.ortName(seite.ueber) : "—"
                onClicked: seite.ort("Über", function (o) { seite.ueber = o })
                onPressAndHold: seite.ueber = null
                description: seite.ueber ? "Lange drücken zum Entfernen" : ""
            }
            ComboBox {
                label: "Zeit gilt für"
                currentIndex: seite.ankunft ? 1 : 0
                menu: ContextMenu {
                    MenuItem { text: "Abfahrt" }
                    MenuItem { text: "Ankunft" }
                }
                onCurrentIndexChanged: seite.ankunft = currentIndex === 1
            }
            ValueButton {
                label: "Datum"
                value: R.datumKurz(seite.wann)
                onClicked: {
                    var d = pageStack.push("Sailfish.Silica.DatePickerDialog", { date: seite.wann })
                    d.accepted.connect(function () {
                        var n = new Date(seite.wann)
                        n.setFullYear(d.year, d.month - 1, d.day)
                        seite.wann = n
                    })
                }
            }
            ValueButton {
                label: "Uhrzeit"
                value: R.zeit([seite.wann.getHours(), seite.wann.getMinutes(), 0])
                onClicked: {
                    var d = pageStack.push("Sailfish.Silica.TimePickerDialog",
                                           { hour: seite.wann.getHours(), minute: seite.wann.getMinutes(), hourMode: DateTime.TwentyFourHours })
                    d.accepted.connect(function () {
                        var n = new Date(seite.wann)
                        n.setHours(d.hour, d.minute, 0, 0)
                        seite.wann = n
                    })
                }
                onPressAndHold: seite.wann = new Date()
            }
            SectionHeader { text: "Filter" }
            TextSwitch { id: direkt; text: "Nur Direktverbindungen" }
            TextSwitch { id: einmal; text: "Höchstens ein Umstieg" }
            TextSwitch { id: nacht; text: "Nur Nachtzüge" }
            TextSwitch { id: rad; text: "Fahrradmitnahme" }
            TextSwitch { id: ohneRes; text: "Ohne Reservierungspflicht" }
            TextSwitch { id: passNetz; text: "Nur im Pass-Netz" }
            ComboBox {
                id: umstieg
                label: "Umstiegszeit mindestens"
                menu: ContextMenu {
                    MenuItem { text: "normal" }
                    MenuItem { text: "10 min" }
                    MenuItem { text: "20 min" }
                    MenuItem { text: "30 min" }
                    MenuItem { text: "45 min" }
                    MenuItem { text: "60 min" }
                }
            }
            Item { width: 1; height: Theme.paddingLarge }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Verbindungen suchen"
                enabled: !!seite.von && !!seite.nach && fenster.status && fenster.status.data
                onClicked: seite.suchen()
            }
        }
        VerticalScrollDecorator { }
    }
}

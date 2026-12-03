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
            MenuItem { text: R.t("Einstellungen", fenster.sprache); onClicked: pageStack.push(Qt.resolvedUrl("InfoSeite.qml")) }
            MenuItem { text: R.t("Mein Pass", fenster.sprache); onClicked: pageStack.push(Qt.resolvedUrl("PassSeite.qml")) }
            MenuItem {
                text: R.t("Tauschen", fenster.sprache)
                onClicked: { var t = seite.von; seite.von = seite.nach; seite.nach = t }
            }
        }
        Column {
            id: spalte
            width: parent.width
            PageHeader { title: "Offline Rail"; description: fenster.bereit ? R.t("offline", fenster.sprache) : R.t("Fahrplan wird geladen …", fenster.sprache) }
            ValueButton {
                label: R.t("Von", fenster.sprache)
                value: seite.von ? R.ortName(seite.von) : R.t("Bahnhof wählen", fenster.sprache)
                onClicked: seite.ort(R.t("Von", fenster.sprache), function (o) { seite.von = o })
            }
            ValueButton {
                label: R.t("Nach", fenster.sprache)
                value: seite.nach ? R.ortName(seite.nach) : R.t("Bahnhof wählen", fenster.sprache)
                onClicked: seite.ort(R.t("Nach", fenster.sprache), function (o) { seite.nach = o })
            }
            ValueButton {
                label: R.t("Über", fenster.sprache)
                value: seite.ueber ? R.ortName(seite.ueber) : "—"
                onClicked: seite.ort(R.t("Über", fenster.sprache), function (o) { seite.ueber = o })
                onPressAndHold: seite.ueber = null
                description: seite.ueber ? R.t("Lange drücken zum Entfernen", fenster.sprache) : ""
            }
            ComboBox {
                label: R.t("Zeit gilt für", fenster.sprache)
                currentIndex: seite.ankunft ? 1 : 0
                menu: ContextMenu {
                    MenuItem { text: R.t("Abfahrt", fenster.sprache) }
                    MenuItem { text: R.t("Ankunft", fenster.sprache) }
                }
                onCurrentIndexChanged: seite.ankunft = currentIndex === 1
            }
            ValueButton {
                label: R.t("Datum", fenster.sprache)
                value: R.datumKurz(seite.wann, fenster.sprache)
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
                label: R.t("Uhrzeit", fenster.sprache)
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
            SectionHeader { text: R.t("Filter", fenster.sprache) }
            TextSwitch { id: direkt; text: R.t("Nur Direktverbindungen", fenster.sprache) }
            TextSwitch { id: einmal; text: R.t("Höchstens ein Umstieg", fenster.sprache) }
            TextSwitch { id: nacht; text: R.t("Nur Nachtzüge", fenster.sprache) }
            TextSwitch { id: rad; text: R.t("Fahrradmitnahme", fenster.sprache) }
            TextSwitch { id: ohneRes; text: R.t("Ohne Reservierungspflicht", fenster.sprache) }
            TextSwitch { id: passNetz; text: R.t("Nur im Pass-Netz", fenster.sprache) }
            ComboBox {
                id: umstieg
                label: R.t("Umstiegszeit mindestens", fenster.sprache)
                menu: ContextMenu {
                    MenuItem { text: R.t("normal", fenster.sprache) }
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
                text: R.t("Verbindungen suchen", fenster.sprache)
                enabled: !!seite.von && !!seite.nach && fenster.status && fenster.status.data
                onClicked: seite.suchen()
            }
        }
        VerticalScrollDecorator { }
    }
}

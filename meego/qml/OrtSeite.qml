import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// Station search in the offline timetable; without text: recently used.
Page {
    id: seite
    tools: Zurueck { }
    property string titel: R.t("Bahnhof", fenster.sprache)
    property variant ergebnisse: []
    property variant zuletzt: []
    property string fehler: ""
    signal gewaehlt(variant ort)

    Component.onCompleted: { alt.senden("recent", {}); feld.forceActiveFocus() }
    function nehmen(o) {
        merken.senden("remember", o)
        seite.gewaehlt(o)
        pageStack.pop()
    }
    Anfrage { id: alt; onFertig: seite.zuletzt = daten.stations }
    Anfrage { id: merken }
    Anfrage {
        id: suche
        onFertig: { seite.ergebnisse = daten.stations; seite.fehler = daten.stations.length === 0 ? R.t("Nichts gefunden.", fenster.sprache) : "" }
        onFehler: seite.fehler = R.fehlerText(text, fenster.sprache)
    }
    Timer {
        id: warte
        interval: 400
        onTriggered: {
            if (feld.text.length < 2) { suche.abbrechen(); seite.ergebnisse = []; seite.fehler = ""; return }
            suche.senden("search", { q: feld.text })
        }
    }
    Kopf { id: kopf; titel: seite.titel; laedt: suche.laeuft }
    TextField {
        id: feld
        anchors { top: kopf.bottom; topMargin: 12; left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16 }
        placeholderText: R.t("Bahnhof oder Ort", fenster.sprache)
        inputMethodHints: Qt.ImhNoPredictiveText
        onTextChanged: warte.restart()
        Keys.onReturnPressed: if (seite.ergebnisse.length > 0) seite.nehmen(seite.ergebnisse[0])
    }
    ListView {
        id: liste
        anchors { top: feld.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        model: feld.text.length >= 2 ? seite.ergebnisse : seite.zuletzt
        header: Label {
            x: 16
            visible: feld.text.length < 2 && seite.zuletzt.length > 0
            height: visible ? 40 : 0
            text: R.t("Zuletzt", fenster.sprache)
            color: "#fdb924"
            font.pixelSize: 20
        }
        delegate: Item {
            width: liste.width
            height: 72
            Rectangle { anchors.fill: parent; color: "#33fdb924"; visible: m.pressed }
            Label {
                anchors { left: parent.left; leftMargin: 16; right: land.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: R.ortName(modelData)
                font.pixelSize: 26
                elide: Text.ElideRight
            }
            Label {
                id: land
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                text: R.ortLand(modelData)
                font.pixelSize: 18
                color: "#8c8c8c"
            }
            MouseArea { id: m; anchors.fill: parent; onClicked: seite.nehmen(modelData) }
        }
        footer: Label {
            x: 16
            width: liste.width - 32
            text: seite.fehler
            visible: seite.fehler !== ""
            color: "#8c8c8c"
            wrapMode: Text.WordWrap
        }
    }
    ScrollDecorator { flickableItem: liste }
}

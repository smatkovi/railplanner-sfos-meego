import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"
import "../rp.js" as R

// Station search in the offline timetable. Without text: recently used.
Page {
    id: seite
    property string titel: R.t("Bahnhof", fenster.sprache)
    property var ergebnisse: []
    property var zuletzt: []
    property string fehler: ""
    signal gewaehlt(var ort)

    onStatusChanged: if (status === PageStatus.Active && feldRef) feldRef.forceActiveFocus()
    Component.onCompleted: alt.senden("recent", {})

    function nehmen(o) {
        merken.senden("remember", o)
        seite.gewaehlt(o)
        pageStack.pop()
    }
    Anfrage { id: alt; onFertig: seite.zuletzt = daten.stations }
    Anfrage { id: merken }
    Anfrage {
        id: suche
        onFertig: {
            seite.ergebnisse = daten.stations
            seite.fehler = daten.stations.length === 0 ? R.t("Nichts gefunden.", fenster.sprache) : ""
        }
        onFehler: seite.fehler = R.fehlerText(text, fenster.sprache)
    }
    Timer {
        id: warte
        interval: 300
        onTriggered: {
            var t = seite.feldRef ? seite.feldRef.text : ""
            if (t.length < 2) { suche.abbrechen(); seite.ergebnisse = []; seite.fehler = ""; return }
            suche.senden("search", { q: t })
        }
    }

    SilicaListView {
        id: liste
        anchors.fill: parent
        header: Column {
            width: liste.width
            PageHeader { title: seite.titel }
            SearchField {
                id: feld
                width: parent.width
                placeholderText: R.t("Bahnhof oder Ort", fenster.sprache)
                inputMethodHints: Qt.ImhNoPredictiveText
                onTextChanged: warte.restart()
                EnterKey.onClicked: if (seite.ergebnisse.length > 0) seite.nehmen(seite.ergebnisse[0])
                Component.onCompleted: seite.feldRef = feld
            }
            SectionHeader { text: R.t("Zuletzt", fenster.sprache); visible: seite.feldRef && seite.feldRef.text.length < 2 && seite.zuletzt.length > 0 }
        }
        model: seite.feldRef && seite.feldRef.text.length >= 2 ? seite.ergebnisse : seite.zuletzt
        delegate: BackgroundItem {
            width: liste.width
            height: Theme.itemSizeSmall
            onClicked: seite.nehmen(modelData)
            Label {
                id: n
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 2 * x - l.width - Theme.paddingMedium
                text: R.ortName(modelData)
                truncationMode: TruncationMode.Fade
                color: highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            Label {
                id: l
                anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                text: R.ortLand(modelData)
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }
        footer: Column {
            width: liste.width
            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: suche.laeuft && seite.ergebnisse.length === 0
                visible: running
                size: BusyIndicatorSize.Small
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: seite.fehler !== ""
                text: seite.fehler
                color: Theme.secondaryColor
                wrapMode: Text.Wrap
            }
        }
        VerticalScrollDecorator { }
    }
    property Item feldRef: null
}

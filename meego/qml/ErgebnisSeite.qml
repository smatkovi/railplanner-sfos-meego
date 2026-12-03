import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// Connection list; earlier / later in the tool bar.
Page {
    id: seite
    tools: ToolBarLayout {
        ToolIcon { iconId: "toolbar-back"; onClicked: pageStack.pop() }
        ToolButtonRow {
            ToolButton { text: R.t("Früher", fenster.sprache); enabled: !suche.laeuft && seite.verbindungen.length > 0; onClicked: suche.senden("earlier", {}) }
            ToolButton { text: R.t("Später", fenster.sprache); enabled: !suche.laeuft && seite.verbindungen.length > 0; onClicked: suche.senden("later", {}) }
        }
    }
    property variant anfrage
    property variant von
    property variant nach
    property variant verbindungen: []
    property string fehler: ""

    Component.onCompleted: suche.senden("route", anfrage)
    Anfrage {
        id: suche
        onFertig: {
            seite.verbindungen = daten.connections
            seite.fehler = daten.connections.length === 0 ? R.t("Keine Verbindung gefunden.", fenster.sprache) : ""
        }
        onFehler: seite.fehler = R.fehlerText(text, fenster.sprache)
    }
    Kopf {
        id: kopf
        titel: R.ortName(seite.von) + " → " + R.ortName(seite.nach)
        untertitel: seite.verbindungen.length > 0 ? R.datumText(seite.verbindungen[0].date, fenster.sprache) : (suche.laeuft ? R.t("suche …", fenster.sprache) : "")
        laedt: suche.laeuft
    }
    ListView {
        id: liste
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        model: seite.verbindungen
        delegate: Item {
            id: zeile
            width: liste.width
            height: inhalt.height + 24
            property variant c: modelData
            Rectangle { anchors.fill: parent; color: "#33fdb924"; visible: m.pressed }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#333333" }
            Column {
                id: inhalt
                x: 16
                width: parent.width - 32
                anchors.verticalCenter: parent.verticalCenter
                Item {
                    width: parent.width
                    height: zeiten.height
                    Label {
                        id: zeiten
                        text: R.zeit(R.abfahrt(zeile.c)) + R.plusTag(R.abfahrt(zeile.c)) + " – " + R.zeit(R.ankunft(zeile.c)) + R.plusTag(R.ankunft(zeile.c))
                        font.pixelSize: 30
                    }
                    Label {
                        anchors { right: parent.right; verticalCenter: zeiten.verticalCenter }
                        text: R.dauer(R.gesamt(zeile.c)) + "  " + (R.umstiege(zeile.c) === 0 ? R.t("direkt", fenster.sprache) : R.umstiege(zeile.c) + R.t("× um", fenster.sprache))
                        font.pixelSize: 20
                        color: "#8c8c8c"
                    }
                }
                Label {
                    width: parent.width
                    text: R.zuege(zeile.c)
                    wrapMode: Text.WordWrap
                    font.pixelSize: 20
                    color: "#fdb924"
                }
            }
            MouseArea {
                id: m
                anchors.fill: parent
                onClicked: pageStack.push(Qt.resolvedUrl("VerbindungSeite.qml"), { verbindung: zeile.c })
            }
        }
    }
    Label {
        anchors.centerIn: parent
        width: parent.width - 64
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        visible: !suche.laeuft && seite.fehler !== ""
        text: seite.fehler
        font.pixelSize: 26
        color: "#8c8c8c"
    }
    BusyIndicator {
        anchors.centerIn: parent
        running: suche.laeuft && seite.verbindungen.length === 0
        visible: running
        platformStyle: BusyIndicatorStyle { size: "large"; inverted: true }
    }
    ScrollDecorator { flickableItem: liste }
}

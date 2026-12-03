import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"
import "../rp.js" as R

// Connection list. Pull down: earlier, push up: later (the kernel keeps
// the result and extends it in either direction).
Page {
    id: seite
    property var anfrage
    property var von
    property var nach
    property var verbindungen: []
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

    SilicaListView {
        id: liste
        anchors.fill: parent
        model: seite.verbindungen
        header: PageHeader {
            title: R.ortName(seite.von) + " → " + R.ortName(seite.nach)
            description: seite.verbindungen.length > 0 ? R.datumText(seite.verbindungen[0].date, fenster.sprache) : ""
        }
        PullDownMenu {
            busy: suche.laeuft
            visible: seite.verbindungen.length > 0
            MenuItem { text: R.t("Früher", fenster.sprache); onClicked: suche.senden("earlier", {}) }
        }
        PushUpMenu {
            busy: suche.laeuft
            visible: seite.verbindungen.length > 0
            MenuItem { text: R.t("Später", fenster.sprache); onClicked: suche.senden("later", {}) }
        }
        delegate: BackgroundItem {
            id: zeile
            width: liste.width
            height: inhalt.height + 2 * Theme.paddingMedium
            property var c: modelData
            property bool neuerTag: index > 0 && String(seite.verbindungen[index - 1].date) !== String(c.date)
            onClicked: {
                fenster.letzte = c
                pageStack.push(Qt.resolvedUrl("VerbindungSeite.qml"), { verbindung: c })
            }
            Column {
                id: inhalt
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter
                Label {
                    visible: zeile.neuerTag
                    text: R.datumText(c.date, fenster.sprache)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.highlightColor
                }
                Item {
                    width: parent.width
                    height: zeiten.height
                    Label {
                        id: zeiten
                        text: R.zeit(R.abfahrt(c)) + R.plusTag(R.abfahrt(c)) + " – " + R.zeit(R.ankunft(c)) + R.plusTag(R.ankunft(c))
                        font.pixelSize: Theme.fontSizeLarge
                        color: zeile.highlighted ? Theme.highlightColor : Theme.primaryColor
                    }
                    Label {
                        anchors { right: parent.right; baseline: zeiten.baseline }
                        text: R.dauer(R.gesamt(c)) + "   " + (R.umstiege(c) === 0 ? R.t("direkt", fenster.sprache) : R.umstiege(c) + R.t("× um", fenster.sprache))
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.secondaryColor
                    }
                }
                Label {
                    width: parent.width
                    text: R.zuege(c)
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: zeile.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                }
            }
        }
        ViewPlaceholder {
            enabled: !suche.laeuft && seite.fehler !== ""
            text: seite.fehler
        }
        BusyIndicator {
            anchors.centerIn: parent
            size: BusyIndicatorSize.Large
            running: suche.laeuft && seite.verbindungen.length === 0
        }
        VerticalScrollDecorator { }
    }
}

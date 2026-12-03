import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"
import "../rp.js" as R

// Ticket of a travel day: barcode and security image from Eurail's server,
// kept on the phone so they also show without network.
Page {
    id: seite
    property var pass
    property var reise
    property string barcode: ""
    property string sicherheit: ""
    property string fehler: ""
    property var legs: []

    Component.onCompleted: holen.senden("ticket", { passId: pass.id, travelId: reise.id })
    Anfrage {
        id: holen
        ziel: Pass
        onFertig: { seite.barcode = daten.barcode; seite.sicherheit = daten.security; seite.legs = daten.legs || [] }
        onFehler: seite.fehler = text
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: spalte.height + Theme.paddingLarge
        Column {
            id: spalte
            width: parent.width
            spacing: Theme.paddingLarge
            PageHeader {
                title: R.isoNachDatum(reise.date, fenster.sprache)
                description: (pass.travellers || []).map(function (t) { return t.first + " " + t.last }).join(", ")
            }
            Rectangle {
                visible: seite.barcode !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 2 * Theme.horizontalPageMargin, Theme.itemSizeHuge * 4)
                height: width
                color: "white"
                Image {
                    anchors.fill: parent
                    anchors.margins: Theme.paddingLarge
                    source: seite.barcode !== "" ? "file://" + seite.barcode : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: false
                }
            }
            Repeater {
                model: seite.legs
                Label {
                    x: Theme.horizontalPageMargin
                    width: spalte.width - 2 * x
                    wrapMode: Text.Wrap
                    text: R.zeit([modelData.dep[0], modelData.dep[1], 0]) + " " + R.ortName({ name: modelData.from })
                          + " → " + R.zeit([modelData.arr[0], modelData.arr[1], 0]) + " " + R.ortName({ name: modelData.to })
                          + "  (" + R.zugName(modelData.train) + ")"
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: spalte.width - 2 * x
                visible: !holen.laeuft && seite.barcode !== "" && seite.legs.length === 0
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: R.t("Für diesen Tag ist noch kein Zug eingecheckt (Mein Pass → Meine Fahrten).", fenster.sprache)
            }
            Image {
                visible: seite.sicherheit !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 2 * Theme.horizontalPageMargin
                source: seite.sicherheit !== "" ? "file://" + seite.sicherheit : ""
                fillMode: Image.PreserveAspectFit
            }
            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: holen.laeuft
                visible: running
                size: BusyIndicatorSize.Large
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: seite.fehler !== ""
                text: seite.fehler
                wrapMode: Text.Wrap
                color: Theme.errorColor
            }
        }
    }
}

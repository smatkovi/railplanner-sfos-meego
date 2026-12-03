import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// Ticket of a travel day: barcode, the checked-in trains of the day and the
// security image; images are kept on the phone for offline use.
Page {
    id: seite
    tools: Zurueck { }
    property variant pass
    property variant reise
    property string barcode: ""
    property string sicherheit: ""
    property variant legs: []
    property string fehler: ""
    Component.onCompleted: holen.senden("ticket", { passId: pass.id, travelId: reise.id })
    Anfrage {
        id: holen
        ziel: Pass
        onFertig: { seite.barcode = daten.barcode; seite.sicherheit = daten.security; seite.legs = daten.legs ? daten.legs : [] }
        onFehler: seite.fehler = text
    }
    Kopf {
        id: kopf
        titel: R.isoNachDatum(reise.date, fenster.sprache)
        untertitel: { var l = []; for (var i = 0; pass.travellers && i < pass.travellers.length; ++i) l.push(pass.travellers[i].first + " " + pass.travellers[i].last); return l.join(", ") }
        laedt: holen.laeuft
    }
    Flickable {
        id: fl
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: spalte.height + 24
        clip: true
        Column {
            id: spalte
            width: parent.width
            spacing: 16
            Item { width: 1; height: 4 }
            Rectangle {
                visible: seite.barcode !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 32, 440)
                height: width
                color: "white"
                Image {
                    anchors.fill: parent
                    anchors.margins: 16
                    source: seite.barcode !== "" ? "file://" + seite.barcode : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: false
                }
            }
            Repeater {
                model: seite.legs
                Label {
                    x: 16
                    width: spalte.width - 32
                    wrapMode: Text.WordWrap
                    font.pixelSize: 22
                    text: R.zeit([modelData.dep[0], modelData.dep[1], 0]) + " " + R.ortName({ name: modelData.from })
                          + " → " + R.zeit([modelData.arr[0], modelData.arr[1], 0]) + " " + R.ortName({ name: modelData.to })
                          + "  (" + R.zugName(modelData.train) + ")"
                }
            }
            Label {
                x: 16
                width: spalte.width - 32
                visible: !holen.laeuft && seite.barcode !== "" && seite.legs.length === 0
                wrapMode: Text.WordWrap
                font.pixelSize: 18
                color: "#8c8c8c"
                text: R.t("Für diesen Tag ist noch kein Zug eingecheckt (Mein Pass → Menü → Meine Fahrten).", fenster.sprache)
            }
            Image {
                visible: seite.sicherheit !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 32
                source: seite.sicherheit !== "" ? "file://" + seite.sicherheit : ""
                fillMode: Image.PreserveAspectFit
            }
            Label { x: 16; width: spalte.width - 32; visible: seite.fehler !== ""; text: seite.fehler; wrapMode: Text.WordWrap; color: "#ff6060" }
        }
    }
    ScrollDecorator { flickableItem: fl }
}

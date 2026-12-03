import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// First start: HAFAS kernel and timetable from the user's own Rail Planner
// package (armeabi-v7a .xapk in MyDocs/Downloads).
Page {
    id: seite
    tools: ToolBarLayout {
        ToolIcon { iconId: "toolbar-back"; visible: fenster.status && fenster.status.data; onClicked: pageStack.pop() }
        ToolIcon { iconId: "toolbar-refresh"; onClicked: fenster.statusHolen() }
    }
    property string fehler: ""
    property string erfolg: ""
    Anfrage {
        id: imp
        onFertig: { seite.erfolg = daten.files + R.t(" Dateien übernommen.", fenster.sprache); fenster.bereit = false; fenster.statusHolen() }
        onFehler: seite.fehler = R.fehlerText(text, fenster.sprache)
    }
    Kopf { id: kopf; titel: R.t("Fahrplan importieren", fenster.sprache); laedt: imp.laeuft }
    Flickable {
        id: fl
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: spalte.height + 24
        clip: true
        Column {
            id: spalte
            x: 16
            width: parent.width - 32
            spacing: 16
            Item { width: 1; height: 8 }
            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                text: R.t("Die Verbindungssuche rechnet mit der HAFAS-Engine und dem Fahrplan aus der Android-App ", fenster.sprache)
                      + R.t("„Interrail/Eurail Rail Planner“. Beides wird einmalig aus deiner eigenen Kopie der App ", fenster.sprache)
                      + R.t("übernommen (etwa 130 MB).", fenster.sprache)
            }
            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: 20
                color: "#fdb924"
                text: R.t("Die .xapk-Fassung „armeabi-v7a“ (z. B. von APKPure) nach MyDocs/Downloads kopieren.", fenster.sprache)
            }
            Repeater {
                id: liste
                model: fenster.status ? fenster.status.candidates : []
                Item {
                    width: spalte.width
                    height: 80
                    Rectangle { anchors.fill: parent; color: "#33fdb924"; visible: m.pressed }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        Label { width: parent.width; text: modelData.replace(/^.*\//, ""); elide: Text.ElideMiddle; font.pixelSize: 24 }
                        Label { width: parent.width; text: modelData.replace(/\/[^\/]*$/, ""); elide: Text.ElideLeft; font.pixelSize: 18; color: "#8c8c8c" }
                    }
                    MouseArea { id: m; anchors.fill: parent; enabled: !imp.laeuft; onClicked: { seite.fehler = ""; seite.erfolg = ""; imp.senden("import", { path: modelData }) } }
                }
            }
            Label {
                width: parent.width
                visible: liste.count === 0
                wrapMode: Text.WordWrap
                color: "#8c8c8c"
                text: R.t("Kein Rail-Planner-Paket gefunden. Nach dem Kopieren oben rechts aktualisieren.", fenster.sprache)
            }
            Label { width: parent.width; visible: imp.laeuft; text: R.t("Entpacke …", fenster.sprache); color: "#fdb924" }
            Label { width: parent.width; visible: seite.fehler !== ""; text: seite.fehler; wrapMode: Text.WordWrap; color: "#ff6060" }
            Label { width: parent.width; visible: seite.erfolg !== ""; text: seite.erfolg + R.t(" Zurück zur Suche.", fenster.sprache); wrapMode: Text.WordWrap; color: "#fdb924" }
        }
    }
}

import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

Page {
    tools: Zurueck { }
    property variant st: fenster.status
    Kopf { id: kopf; titel: R.t("Einstellungen", fenster.sprache) }
    Column {
        anchors { top: kopf.bottom; topMargin: 16; left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16 }
        spacing: 12
        Label { text: "Language / Sprache"; font.pixelSize: 20; color: "#8c8c8c" }
        ButtonRow {
            width: parent.width
            Button { text: "English"; checked: fenster.sprache !== "de"; onClicked: fenster.spracheSetzen("en") }
            Button { text: "Deutsch"; checked: fenster.sprache === "de"; onClicked: fenster.spracheSetzen("de") }
        }
        Zeile { titel: R.t("Gültig", fenster.sprache); wert: st ? R.isoNachDatum(st.periods[0][0], fenster.sprache) + " – " + R.isoNachDatum(st.periods[0][1], fenster.sprache) : "" ; x: -16; width: parent.width + 32 }
        Zeile { titel: R.t("Danach", fenster.sprache); wert: st ? R.isoNachDatum(st.periods[1][0], fenster.sprache) + " – " + R.isoNachDatum(st.periods[1][1], fenster.sprache) : ""; x: -16; width: parent.width + 32 }
        Zeile { titel: R.t("HAFAS-Engine", fenster.sprache); wert: fenster.kernVersion || (fenster.laedt ? R.t("lädt …", fenster.sprache) : "–"); x: -16; width: parent.width + 32 }
        Zeile {
            titel: R.t("Neu importieren", fenster.sprache); wert: R.t("aus einer neueren Rail-Planner-Fassung", fenster.sprache); x: -16; width: parent.width + 32
            onClicked: pageStack.push(Qt.resolvedUrl("ImportSeite.qml"))
        }
        Label {
            width: parent.width
            wrapMode: Text.WordWrap
            font.pixelSize: 18
            color: "#8c8c8c"
            text: R.t("Inoffiziell, nicht von Eurail B.V. oder HaCon. Engine und Fahrplan stammen aus deiner eigenen Kopie der Android-App.", fenster.sprache)
        }
    }
}

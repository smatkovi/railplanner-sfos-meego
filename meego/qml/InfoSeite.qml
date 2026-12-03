import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

Page {
    tools: Zurueck { }
    property variant st: fenster.status
    Kopf { id: kopf; titel: "Fahrplan" }
    Column {
        anchors { top: kopf.bottom; topMargin: 16; left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16 }
        spacing: 12
        Zeile { titel: "Gültig"; wert: st ? R.isoNachDatum(st.periods[0][0]) + " – " + R.isoNachDatum(st.periods[0][1]) : "" ; x: -16; width: parent.width + 32 }
        Zeile { titel: "Danach"; wert: st ? R.isoNachDatum(st.periods[1][0]) + " – " + R.isoNachDatum(st.periods[1][1]) : ""; x: -16; width: parent.width + 32 }
        Zeile { titel: "HAFAS-Engine"; wert: fenster.kernVersion || (fenster.laedt ? "lädt …" : "–"); x: -16; width: parent.width + 32 }
        Zeile {
            titel: "Neu importieren"; wert: "aus einer neueren Rail-Planner-Fassung"; x: -16; width: parent.width + 32
            onClicked: pageStack.push(Qt.resolvedUrl("ImportSeite.qml"))
        }
        Label {
            width: parent.width
            wrapMode: Text.WordWrap
            font.pixelSize: 18
            color: "#8c8c8c"
            text: "Inoffiziell, nicht von Eurail B.V. oder HaCon. Engine und Fahrplan stammen aus deiner eigenen Kopie der Android-App."
        }
    }
}

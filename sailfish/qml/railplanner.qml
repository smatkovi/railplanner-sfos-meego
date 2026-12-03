import QtQuick 2.0
import Sailfish.Silica 1.0
import "pages"
import "components"
import "rp.js" as R

// RailPlanner offline for Sailfish OS. All journey planning happens in the
// engine child process (context property "Dienst"), which runs the HAFAS
// kernel from the user's own Rail Planner package.
ApplicationWindow {
    id: fenster
    initialPage: Component { StartSeite { } }
    cover: Qt.resolvedUrl("cover/CoverPage.qml")
    allowedOrientations: defaultAllowedOrientations

    property var status: null          // engine status (data, periods, candidates)
    property bool bereit: false        // kernel loaded
    property string kernVersion: ""
    property var letzte: null          // last viewed connection, for the cover

    function statusHolen() { st.senden("status", {}) }
    Component.onCompleted: statusHolen()
    Anfrage {
        id: st
        onFertig: {
            fenster.status = daten
            if (!daten.data)
                pageStack.push(Qt.resolvedUrl("pages/ImportSeite.qml"))
            else if (!fenster.bereit)
                laden.senden("init", {})
        }
    }
    // Loading the timetable takes a moment (seconds on newer phones); do it
    // right away so the first search does not wait for it.
    Anfrage {
        id: laden
        onFertig: { fenster.bereit = true; fenster.kernVersion = daten.version || "" }
        onFehler: fenster.meldung(R.fehlerText(text))
    }
    function meldung(text) { notiz.text = text; notiz.show() }
    Notice { id: notiz; duration: Notice.Long }
}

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
    property string sprache: "en"      // interface language, "en" (default) or "de"

    function spracheSetzen(l) {
        sprache = l
        einst.senden("set_settings", { lang: l })
        passSprache.senden("lang", { lang: l })
    }
    Anfrage {
        id: einst
        onFertig: { fenster.sprache = daten.lang; passSprache.senden("lang", { lang: daten.lang }) }
    }
    Anfrage { id: passSprache; ziel: Pass }

    function statusHolen() { st.senden("status", {}) }
    Component.onCompleted: { einst.senden("settings", {}); statusHolen(); heute.senden("status", {}) }
    // a travel day is active today: show the ticket straight away (from the
    // saved pass, works offline); Back leads to the journey planner
    Anfrage {
        id: heute
        ziel: Pass
        onFertig: {
            var h = R.heutigesTicket(daten.passes)
            if (h && pageStack.depth === 1) {
                pageStack.completeAnimation()
                pageStack.push(Qt.resolvedUrl("pages/TicketSeite.qml"), { pass: h.pass, reise: h.reise })
            }
        }
    }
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
        onFehler: fenster.meldung(R.fehlerText(text, fenster.sprache))
    }
    function meldung(text) { notiz.text = text; notiz.show() }
    Notice { id: notiz; duration: Notice.Long }
}

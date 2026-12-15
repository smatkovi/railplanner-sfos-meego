import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// RailPlanner offline for Harmattan. One file per page; journey planning in
// the engine child process (context property "Dienst", Anfrage.qml).
PageStackWindow {
    id: fenster
    showStatusBar: true
    initialPage: StartSeite { }

    property variant status: null
    property bool bereit: false
    property bool laedt: false
    property string kernVersion: ""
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
    Component.onCompleted: {
        theme.inverted = true
        einst.senden("settings", {})
        statusHolen()
        heute.senden("status", {})
    }
    // a travel day is active today: show the ticket straight away (from the
    // saved pass, works offline); Back leads to the journey planner
    Anfrage {
        id: heute
        ziel: Pass
        onFertig: {
            var h = R.heutigesTicket(daten.passes)
            if (h && pageStack.depth === 1)
                pageStack.push(Qt.resolvedUrl("TicketSeite.qml"), { pass: h.pass, reise: h.reise })
        }
    }
    Anfrage {
        id: st
        onFertig: {
            fenster.status = daten
            if (!daten.data)
                pageStack.push(Qt.resolvedUrl("ImportSeite.qml"))
            else if (!fenster.bereit && !fenster.laedt) {
                fenster.laedt = true
                laden.senden("init", {})
            }
        }
    }
    // Reading the timetable takes about half a minute on the N9; start at once.
    Anfrage {
        id: laden
        onFertig: { fenster.laedt = false; fenster.bereit = true; fenster.kernVersion = daten.version || "" }
        onFehler: { fenster.laedt = false; fenster.meldung(R.fehlerText(text, fenster.sprache)) }
    }

    function meldung(text) {
        bannerText.text = text
        banner.opacity = 1
        bannerZeit.restart()
    }
    Rectangle {
        id: banner
        z: 100
        x: 8; y: 44
        width: parent.width - 16
        height: bannerText.height + 32
        radius: 6
        color: "#e6202020"
        border.color: "#fdb924"
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Text {
            id: bannerText
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 32
            wrapMode: Text.WordWrap
            color: "white"
            font.pixelSize: 22
        }
        MouseArea { anchors.fill: parent; onClicked: banner.opacity = 0 }
        Timer { id: bannerZeit; interval: 4000; onTriggered: banner.opacity = 0 }
    }
}

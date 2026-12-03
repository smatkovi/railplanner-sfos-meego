import QtQuick 1.1
import "rp.js" as R

// One request to the engine (as on Sailfish, components/Anfrage.qml).
//
//   Anfrage { id: suche; onFertig: liste = daten; onFehler: meldung(text) }
//   suche.senden("search", { q: "Wien" })
//
// Jede Antwort geht an alle Bausteine; jeder nimmt nur die mit seiner
// Nummer und zerlegt auch nur die. Wer neu sendet, bevor die alte Antwort
// da ist, bekommt die alte nicht mehr -- so ueberholt eine spaete Antwort
// auf eine verworfene Suche nie die aktuelle.
Item {
    id: anfrage
    // which child process: Dienst (timetable engine) or Pass (mobile pass)
    property QtObject ziel: Dienst
    property int nummer: -1
    property bool laeuft: nummer >= 0
    signal fertig(variant daten)
    signal fehler(string text)

    function senden(befehl, werte) {
        nummer = ziel.anfrage(befehl, JSON.stringify(werte ? werte : {}))
    }
    function abbrechen() { nummer = -1 }

    Connections {
        target: anfrage.ziel
        onAntwort: {
            if (id !== anfrage.nummer)
                return
            anfrage.nummer = -1
            var wert
            try {
                wert = JSON.parse(daten)
            } catch (e) {
                anfrage.fehler(R.t("Unlesbare Antwort des Dienstes", fenster.sprache))
                return
            }
            if (ok)
                anfrage.fertig(wert)
            else
                anfrage.fehler(String(wert))
        }
    }
}

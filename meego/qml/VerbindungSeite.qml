import QtQuick 1.1
import com.nokia.meego 1.1
import "rp.js" as R

// One connection: trains with departure/arrival, tap for intermediate stops.
Page {
    id: seite
    property variant verbindung
    tools: ToolBarLayout {
        ToolIcon { iconId: "toolbar-back"; onClicked: pageStack.pop() }
        ToolButton { text: R.t("Zu meinen Fahrten", fenster.sprache); enabled: !merken.laeuft; onClicked: merken.senden("trip_add", { connection: seite.verbindung }) }
    }
    Anfrage {
        id: merken
        ziel: Pass
        onFertig: fenster.meldung(R.t("Zu „Meine Fahrten“ hinzugefügt.", fenster.sprache))
        onFehler: fenster.meldung(text)
    }
    Kopf {
        id: kopf
        titel: R.zeit(R.abfahrt(verbindung)) + " – " + R.zeit(R.ankunft(verbindung)) + R.plusTag(R.ankunft(verbindung))
        untertitel: R.datumText(verbindung.date, fenster.sprache) + " · " + R.dauer(R.gesamt(verbindung)) + " · "
                    + (R.umstiege(verbindung) === 0 ? R.t("direkt", fenster.sprache) : R.umstiege(verbindung) + R.t(" Umstiege", fenster.sprache))
    }
    Flickable {
        id: fl
        anchors { top: kopf.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: spalte.height + 24
        clip: true
        Column {
            id: spalte
            width: parent.width
            Repeater {
                model: verbindung.sections
                Column {
                    id: abschnitt
                    width: spalte.width
                    property variant s: modelData
                    property bool zug: s.train !== undefined
                    property bool offen: false
                    Label {
                        visible: !abschnitt.zug
                        x: 32
                        width: parent.width - 48
                        height: visible ? implicitHeight + 16 : 0
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 18
                        color: "#8c8c8c"
                        text: {
                            var a = R.ortName(s.dep.loc), b = R.ortName(s.arr.loc)
                            var m = R.minuten(s.arr.arr || s.arr.dep) - R.minuten(s.dep.dep || s.dep.arr)
                            return (a === b ? R.t("Umstieg", fenster.sprache) : R.t("Fußweg nach ", fenster.sprache) + b) + (m > 0 ? " · " + m + " min" : "")
                        }
                    }
                    Item {
                        visible: abschnitt.zug
                        width: parent.width
                        height: visible ? block.height + 20 : 0
                        Rectangle { anchors.fill: parent; color: "#33fdb924"; visible: mz.pressed }
                        Rectangle { x: 8; width: 4; anchors { top: block.top; bottom: block.bottom }
                color: "#fdb924" }
                        Column {
                            id: block
                            x: 24
                            width: parent.width - 40
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Label { width: parent.width; text: R.zeit(s.dep.dep) + R.plusTag(s.dep.dep) + "  " + R.ortName(s.dep.loc); font.pixelSize: 26; font.bold: true; elide: Text.ElideRight }
                            Label {
                                width: parent.width
                                text: R.zugName(s.train) + "   " + R.dauer(R.minuten(s.arr.arr) - R.minuten(s.dep.dep))
                                      + (s.stops && s.stops.length > 2 ? "   " + (s.stops.length - 2) + R.t(" Halte ", fenster.sprache) + (abschnitt.offen ? "▴" : "▾") : "")
                                color: "#fdb924"
                                font.pixelSize: 20
                            }
                            Repeater {
                                model: abschnitt.offen ? s.stops.slice(1, s.stops.length - 1) : []
                                Label {
                                    width: block.width
                                    text: R.zeit(modelData.dep || modelData.arr) + "  " + R.ortName(modelData.loc)
                                    font.pixelSize: 18
                                    color: "#8c8c8c"
                                    elide: Text.ElideRight
                                }
                            }
                            Label {
                                width: parent.width
                                visible: abschnitt.offen && s.attrs !== undefined && s.attrs.length > 0
                                wrapMode: Text.WordWrap
                                font.pixelSize: 18
                                color: "#c8a040"
                                text: {
                                    var l = []
                                    for (var i = 0; s.attrs && i < s.attrs.length; ++i) l.push(s.attrs[i][1])
                                    return l.join(" · ")
                                }
                            }
                            Label { width: parent.width; text: R.zeit(s.arr.arr) + R.plusTag(s.arr.arr) + "  " + R.ortName(s.arr.loc); font.pixelSize: 26; font.bold: true; elide: Text.ElideRight }
                        }
                        MouseArea { id: mz; anchors.fill: parent; onClicked: abschnitt.offen = !abschnitt.offen }
                    }
                }
            }
            Label {
                x: 16
                width: parent.width - 32
                wrapMode: Text.WordWrap
                font.pixelSize: 18
                color: "#8c8c8c"
                text: R.t("Planmäßiger Fahrplan ohne Echtzeit. Zug antippen: Zwischenhalte und Ausstattung.", fenster.sprache)
            }
        }
    }
    ScrollDecorator { flickableItem: fl }
}

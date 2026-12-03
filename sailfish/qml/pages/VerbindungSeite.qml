import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"
import "../rp.js" as R

// One connection: every train with departure, arrival and (expandable)
// intermediate stops; transfers in between.
Page {
    id: seite
    property var verbindung

    Anfrage {
        id: merken
        ziel: Pass
        onFertig: fenster.meldung(R.t("Zu „Meine Fahrten“ hinzugefügt.", fenster.sprache))
        onFehler: fenster.meldung(text)
    }
    SilicaFlickable {
        anchors.fill: parent
        contentHeight: spalte.height + Theme.paddingLarge
        PullDownMenu {
            MenuItem { text: R.t("Zu meinen Fahrten (Pass)", fenster.sprache); onClicked: merken.senden("trip_add", { connection: seite.verbindung }) }
        }
        Column {
            id: spalte
            width: parent.width
            PageHeader {
                title: R.zeit(R.abfahrt(verbindung)) + " – " + R.zeit(R.ankunft(verbindung)) + R.plusTag(R.ankunft(verbindung))
                description: R.datumText(verbindung.date, fenster.sprache) + " · " + R.dauer(R.gesamt(verbindung))
                             + " · " + (R.umstiege(verbindung) === 0 ? R.t("direkt", fenster.sprache) : R.umstiege(verbindung) + R.t(" Umstiege", fenster.sprache))
            }
            Repeater {
                model: verbindung.sections
                Column {
                    id: abschnitt
                    width: spalte.width
                    property var s: modelData
                    property bool zug: s.train !== undefined
                    property bool offen: false

                    // transfer / walk
                    Label {
                        visible: !abschnitt.zug
                        x: Theme.horizontalPageMargin * 2
                        width: parent.width - x - Theme.horizontalPageMargin
                        topPadding: Theme.paddingSmall
                        bottomPadding: Theme.paddingSmall
                        wrapMode: Text.Wrap
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryColor
                        text: {
                            var a = R.ortName(s.dep.loc), b = R.ortName(s.arr.loc)
                            var m = R.minuten(s.arr.arr || s.arr.dep) - R.minuten(s.dep.dep || s.dep.arr)
                            return (a === b ? R.t("Umstieg", fenster.sprache) : R.t("Fußweg nach ", fenster.sprache) + b) + (m > 0 ? " · " + m + " min" : "")
                        }
                    }
                    BackgroundItem {
                        visible: abschnitt.zug
                        width: parent.width
                        height: block.height + 2 * Theme.paddingMedium
                        onClicked: abschnitt.offen = !abschnitt.offen
                        Rectangle {
                            x: Theme.horizontalPageMargin - Theme.paddingMedium
                            width: Theme.paddingSmall / 2
                            anchors { top: block.top; bottom: block.bottom }
                            color: Theme.highlightColor
                            opacity: 0.6
                        }
                        Column {
                            id: block
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.paddingSmall
                            Item {
                                width: parent.width; height: ab.height
                                Label { id: ab; text: R.zeit(s.dep.dep) + R.plusTag(s.dep.dep); font.bold: true; width: Theme.itemSizeSmall * 1.2 }
                                Label {
                                    anchors.left: ab.right; anchors.right: parent.right
                                    text: R.ortName(s.dep.loc); truncationMode: TruncationMode.Fade
                                }
                            }
                            Label {
                                x: Theme.itemSizeSmall * 1.2
                                width: parent.width - x
                                text: R.zugName(s.train) + "   " + R.dauer(R.minuten(s.arr.arr) - R.minuten(s.dep.dep))
                                      + (s.stops.length > 2 ? "   " + (s.stops.length - 2) + R.t(" Halte ", fenster.sprache) + (abschnitt.offen ? "▴" : "▾") : "")
                                color: Theme.highlightColor
                                font.pixelSize: Theme.fontSizeSmall
                            }
                            Repeater {
                                model: abschnitt.offen ? s.stops.slice(1, s.stops.length - 1) : []
                                Item {
                                    width: block.width; height: hz.height
                                    Label {
                                        id: hz
                                        width: Theme.itemSizeSmall * 1.2
                                        text: R.zeit(modelData.dep || modelData.arr)
                                        font.pixelSize: Theme.fontSizeExtraSmall
                                        color: Theme.secondaryColor
                                    }
                                    Label {
                                        anchors.left: hz.right; anchors.right: parent.right
                                        text: R.ortName(modelData.loc)
                                        font.pixelSize: Theme.fontSizeExtraSmall
                                        color: Theme.secondaryColor
                                        truncationMode: TruncationMode.Fade
                                    }
                                }
                            }
                            Label {
                                x: Theme.itemSizeSmall * 1.2
                                width: parent.width - x
                                visible: abschnitt.offen && s.attrs && s.attrs.length > 0
                                wrapMode: Text.Wrap
                                font.pixelSize: Theme.fontSizeExtraSmall
                                color: Theme.secondaryHighlightColor
                                text: {
                                    var l = []
                                    for (var i = 0; s.attrs && i < s.attrs.length; ++i) l.push(s.attrs[i][1])
                                    return l.join(" · ")
                                }
                            }
                            Item {
                                width: parent.width; height: an.height
                                Label { id: an; text: R.zeit(s.arr.arr) + R.plusTag(s.arr.arr); font.bold: true; width: Theme.itemSizeSmall * 1.2 }
                                Label {
                                    anchors.left: an.right; anchors.right: parent.right
                                    text: R.ortName(s.arr.loc); truncationMode: TruncationMode.Fade
                                }
                            }
                        }
                    }
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                topPadding: Theme.paddingLarge
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: R.t("Planmäßiger Fahrplan ohne Echtzeit. Zug antippen: Zwischenhalte und Ausstattung.", fenster.sprache)
            }
        }
        VerticalScrollDecorator { }
    }
}

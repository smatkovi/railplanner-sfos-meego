import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import "../components"
import "../rp.js" as R

// First start: the HAFAS kernel and the timetable come from the user's own
// copy of the Interrail/Eurail Rail Planner app (.xapk or .apk).
Page {
    id: seite
    backNavigation: fenster.status && fenster.status.data
    property string fehler: ""
    property string erfolg: ""

    function holen(pfad) {
        seite.fehler = ""
        seite.erfolg = ""
        imp.senden("import", { path: pfad })
    }
    Anfrage {
        id: imp
        onFertig: {
            seite.erfolg = daten.files + R.t(" Dateien übernommen.", fenster.sprache)
            fenster.bereit = false
            fenster.statusHolen()
        }
        onFehler: seite.fehler = R.fehlerText(text, fenster.sprache)
    }
    Component {
        id: waehler
        FilePickerPage {
            title: R.t("Rail-Planner-Paket", fenster.sprache)
            nameFilters: ["*.xapk", "*.apk"]
            onSelectedContentPropertiesChanged: seite.holen(selectedContentProperties.filePath)
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: spalte.height + Theme.paddingLarge
        PullDownMenu {
            MenuItem { text: R.t("Datei wählen …", fenster.sprache); onClicked: pageStack.push(waehler) }
            MenuItem { text: R.t("Neu suchen", fenster.sprache); onClicked: fenster.statusHolen() }
        }
        Column {
            id: spalte
            width: parent.width
            spacing: Theme.paddingMedium
            PageHeader { title: R.t("Fahrplan importieren", fenster.sprache) }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                text: R.t("Die Verbindungssuche rechnet mit der HAFAS-Engine und dem Fahrplan ", fenster.sprache)
                      + R.t("aus der Android-App „Interrail/Eurail Rail Planner“. Beides ist nicht ", fenster.sprache)
                      + R.t("in diesem Paket enthalten, sondern wird einmalig aus deiner eigenen ", fenster.sprache)
                      + R.t("Kopie der App übernommen (etwa 130 MB).", fenster.sprache)
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                text: R.t("Lade die App als .xapk (z. B. von APKPure) in den Download-Ordner. ", fenster.sprache)
                      + R.t("Dieses Telefon braucht die Fassung „", fenster.sprache)
                      + (fenster.status ? fenster.status.abi : "") + R.t("“.", fenster.sprache)
            }
            SectionHeader { text: R.t("Gefunden", fenster.sprache); visible: liste.count > 0 }
            Repeater {
                id: liste
                model: fenster.status ? fenster.status.candidates : []
                BackgroundItem {
                    width: spalte.width
                    height: Theme.itemSizeMedium
                    enabled: !imp.laeuft
                    onClicked: seite.holen(modelData)
                    Column {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        anchors.verticalCenter: parent.verticalCenter
                        Label {
                            width: parent.width
                            text: modelData.replace(/^.*\//, "")
                            truncationMode: TruncationMode.Fade
                        }
                        Label {
                            width: parent.width
                            text: modelData.replace(/\/[^\/]*$/, "")
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryColor
                            truncationMode: TruncationMode.Fade
                        }
                    }
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: liste.count === 0
                wrapMode: Text.Wrap
                color: Theme.secondaryColor
                text: R.t("Im Download-Ordner liegt kein Rail-Planner-Paket. Oben ziehen: „Datei wählen …“.", fenster.sprache)
            }
            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                size: BusyIndicatorSize.Medium
                running: imp.laeuft
                visible: running
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: imp.laeuft
                horizontalAlignment: Text.AlignHCenter
                text: R.t("Entpacke …", fenster.sprache)
                color: Theme.secondaryHighlightColor
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                visible: seite.fehler !== ""
                text: seite.fehler
                color: Theme.errorColor
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                visible: seite.erfolg !== ""
                text: seite.erfolg + R.t(" Zurück zur Suche wischen.", fenster.sprache)
                color: Theme.highlightColor
            }
        }
    }
}

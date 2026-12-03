import QtQuick 2.0
import Sailfish.Silica 1.0
import "../rp.js" as R

Page {
    property var st: fenster.status
    SilicaFlickable {
        anchors.fill: parent
        contentHeight: spalte.height + Theme.paddingLarge
        PullDownMenu {
            MenuItem { text: R.t("Neu importieren", fenster.sprache); onClicked: pageStack.push(Qt.resolvedUrl("ImportSeite.qml")) }
        }
        Column {
            id: spalte
            width: parent.width
            PageHeader { title: R.t("Einstellungen", fenster.sprache) }
            ComboBox {
                label: "Language / Sprache"
                currentIndex: fenster.sprache === "de" ? 1 : 0
                menu: ContextMenu {
                    MenuItem { text: "English"; onClicked: fenster.spracheSetzen("en") }
                    MenuItem { text: "Deutsch"; onClicked: fenster.spracheSetzen("de") }
                }
            }
            SectionHeader { text: R.t("Fahrplan", fenster.sprache) }
            DetailItem {
                label: R.t("Gültig", fenster.sprache)
                value: st ? R.isoNachDatum(st.periods[0][0], fenster.sprache) + " – " + R.isoNachDatum(st.periods[0][1], fenster.sprache) : ""
            }
            DetailItem {
                label: R.t("Danach", fenster.sprache)
                visible: st && st.periods[1][0] !== ""
                value: st ? R.isoNachDatum(st.periods[1][0], fenster.sprache) + " – " + R.isoNachDatum(st.periods[1][1], fenster.sprache) : ""
            }
            DetailItem { label: R.t("HAFAS-Engine", fenster.sprache); value: fenster.kernVersion || (fenster.bereit ? "?" : R.t("lädt …", fenster.sprache)) }
            DetailItem { label: R.t("Architektur", fenster.sprache); value: st ? st.abi : "" }
            DetailItem { label: R.t("Ordner", fenster.sprache); value: st ? st.dir : "" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                topPadding: Theme.paddingLarge
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                text: R.t("Inoffiziell, nicht von Eurail B.V. oder HaCon. Engine und Fahrplan stammen aus ", fenster.sprache)
                      + R.t("deiner eigenen Kopie der Android-App Rail Planner; für einen neuen Fahrplan ", fenster.sprache)
                      + R.t("eine neuere Fassung der App importieren.", fenster.sprache)
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                topPadding: Theme.paddingMedium
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: R.t("Version ", fenster.sprache) + Qt.application.version
            }
        }
    }
}

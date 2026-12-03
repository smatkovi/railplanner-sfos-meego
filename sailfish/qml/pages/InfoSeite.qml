import QtQuick 2.0
import Sailfish.Silica 1.0
import "../rp.js" as R

Page {
    property var st: fenster.status
    SilicaFlickable {
        anchors.fill: parent
        contentHeight: spalte.height + Theme.paddingLarge
        PullDownMenu {
            MenuItem { text: "Neu importieren"; onClicked: pageStack.push(Qt.resolvedUrl("ImportSeite.qml")) }
        }
        Column {
            id: spalte
            width: parent.width
            PageHeader { title: "Fahrplan" }
            DetailItem {
                label: "Gültig"
                value: st ? R.isoNachDatum(st.periods[0][0]) + " – " + R.isoNachDatum(st.periods[0][1]) : ""
            }
            DetailItem {
                label: "Danach"
                visible: st && st.periods[1][0] !== ""
                value: st ? R.isoNachDatum(st.periods[1][0]) + " – " + R.isoNachDatum(st.periods[1][1]) : ""
            }
            DetailItem { label: "HAFAS-Engine"; value: fenster.kernVersion || (fenster.bereit ? "?" : "lädt …") }
            DetailItem { label: "Architektur"; value: st ? st.abi : "" }
            DetailItem { label: "Ordner"; value: st ? st.dir : "" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                topPadding: Theme.paddingLarge
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                text: "Inoffiziell, nicht von Eurail B.V. oder HaCon. Engine und Fahrplan stammen aus "
                      + "deiner eigenen Kopie der Android-App Rail Planner; für einen neuen Fahrplan "
                      + "eine neuere Fassung der App importieren."
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                topPadding: Theme.paddingMedium
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: "Version " + Qt.application.version
            }
        }
    }
}

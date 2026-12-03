import QtQuick 2.0
import Sailfish.Silica 1.0
import "../rp.js" as R

CoverBackground {
    property var c: fenster.letzte
    Column {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.paddingLarge
        spacing: Theme.paddingSmall
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "Offline Rail"
            color: Theme.secondaryColor
            visible: !c
        }
        Label {
            width: parent.width
            visible: !!c
            text: c ? R.zeit(R.abfahrt(c)) + " " + R.ortName(c.sections[0].dep.loc) : ""
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeSmall
        }
        Label {
            width: parent.width
            visible: !!c
            text: c ? R.zeit(R.ankunft(c)) + R.plusTag(R.ankunft(c)) + " " + R.ortName(c.sections[c.sections.length - 1].arr.loc) : ""
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeSmall
        }
        Label {
            width: parent.width
            visible: !!c
            text: c ? R.zuege(c) : ""
            wrapMode: Text.Wrap
            maximumLineCount: 3
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
        }
    }
}

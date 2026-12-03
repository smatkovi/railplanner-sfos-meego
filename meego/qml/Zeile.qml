import QtQuick 1.1
import com.nokia.meego 1.1

// A tappable two-line row (small grey title, large value), like the
// settings lists of the stock apps.
Item {
    id: zeile
    property alias titel: t.text
    property alias wert: w.text
    signal clicked
    signal pressAndHold
    width: parent ? parent.width : 480
    height: 88
    Rectangle { anchors.fill: parent; color: "#33fdb924"; visible: m.pressed }
    Column {
        anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
        Label { id: t; width: parent.width; font.pixelSize: 20; color: "#8c8c8c"; elide: Text.ElideRight }
        Label { id: w; width: parent.width; font.pixelSize: 26; elide: Text.ElideRight }
    }
    MouseArea { id: m; anchors.fill: parent; onClicked: zeile.clicked(); onPressAndHold: zeile.pressAndHold() }
}

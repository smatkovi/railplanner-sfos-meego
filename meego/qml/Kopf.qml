import QtQuick 1.1
import com.nokia.meego 1.1

// Title bar in Rail Planner's colours, built like the header of the stock
// apps (72 px in portrait), optional second line and a spinner while busy.
Rectangle {
    id: kopf
    property alias titel: titelText.text
    property alias untertitel: unterText.text
    property bool laedt: false
    signal clicked

    width: parent ? parent.width : 480
    height: screen.currentOrientation === Screen.Landscape ? 56 : 72
    color: "#211b46"
    z: 10
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 3
        color: "#fdb924"
    }
    MouseArea { anchors.fill: parent; onClicked: kopf.clicked() }
    Column {
        anchors { left: parent.left; leftMargin: 16; right: rad.left; rightMargin: 8
                  verticalCenter: parent.verticalCenter; verticalCenterOffset: -1 }
        Text {
            id: titelText
            width: parent.width
            color: "white"
            font.pixelSize: unterText.text === "" ? 28 : 24
            font.family: "Nokia Pure Text Light"
            elide: Text.ElideRight
        }
        Text {
            id: unterText
            visible: text !== ""
            width: parent.width
            color: "#fdb924"
            font.pixelSize: 18
            elide: Text.ElideRight
        }
    }
    BusyIndicator {
        id: rad
        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
        running: kopf.laedt
        visible: kopf.laedt
        width: visible ? implicitWidth : 0
        platformStyle: BusyIndicatorStyle { inverted: true }
    }
}

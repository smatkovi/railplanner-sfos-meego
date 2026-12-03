import QtQuick 1.1
import com.nokia.meego 1.1

// Label with a switch on the right.
Item {
    property alias text: l.text
    property alias checked: s.checked
    width: parent ? parent.width : 480
    height: 72
    Label {
        id: l
        anchors { left: parent.left; leftMargin: 16; right: s.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        font.pixelSize: 24
        elide: Text.ElideRight
    }
    Switch { id: s; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } }
}
